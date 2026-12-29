"""Unit tests for scripts/site/hooks.py (stdlib only; run with python3 -I).

Set SITE_HOOKS_PATH to load a different hooks file (used for regression proofs).
"""
import importlib.util
import json
import os
import re
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
HOOKS_PATH = os.environ.get('SITE_HOOKS_PATH') or os.path.join(REPO, 'scripts', 'site', 'hooks.py')

_spec = importlib.util.spec_from_file_location('site_hooks_under_test', HOOKS_PATH)
hooks = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(hooks)

BLOB = 'https://github.com/kdcllc/skills/blob/master/'
DDIR = 'docs'
PAGE = 'docs/skills/foo.md'


def rw(md, src=PAGE, page=PAGE):
    return hooks.rewrite_links(md, src, page, BLOB, DDIR)


class RewriteLinksTests(unittest.TestCase):
    def test_1_link_escaping_docs_becomes_blob_url_with_anchor(self):
        out = rw('[s](../../skills/foo/SKILL.md#usage)')
        self.assertEqual(out, '[s](' + BLOB + 'skills/foo/SKILL.md#usage)')

    def test_2_link_inside_docs_becomes_page_relative(self):
        out = rw('[x](../index.md#top)')
        self.assertEqual(out, '[x](../index.md#top)')
        out = rw('[x](other.md)', src='docs/skills/foo.md')
        self.assertEqual(out, '[x](other.md)')
        out = rw('[x](bar.md)', src='docs/skills/foo.md', page='docs/a/b/page.md')
        self.assertEqual(out, '[x](../../skills/bar.md)')

    def test_3_external_mailto_and_anchor_untouched(self):
        for link in ('https://example.com/a', 'http://example.com', 'mailto:a@b.c', '#sec'):
            md = '[t](%s)' % link
            self.assertEqual(rw(md), md)

    def test_4_code_fences_and_inline_code_untouched(self):
        fenced = '```\n[a](../../README.md)\n```'
        self.assertEqual(rw(fenced), fenced)
        tilde = '~~~\n[a](../../README.md)\n~~~'
        self.assertEqual(rw(tilde), tilde)
        inline = 'see `[a](../../README.md)` here'
        self.assertEqual(rw(inline), inline)
        # a real link after the fence is still rewritten
        out = rw('```\nx\n```\n[a](../../README.md)')
        self.assertTrue(out.endswith('[a](' + BLOB + 'README.md)'))

    def test_5_image_links_rewritten(self):
        out = rw('![img](../../assets/pic.png)')
        self.assertEqual(out, '![img](' + BLOB + 'assets/pic.png)')

    def test_6_absolute_docs_blob_url_becomes_page_relative(self):
        out = rw('[x](' + BLOB + 'docs/skills/bar.md#h)')
        self.assertEqual(out, '[x](bar.md#h)')


class IncludeReadmeTests(unittest.TestCase):
    def _root(self, readme=None):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        if readme is not None:
            d = os.path.join(tmp.name, 'skills', 'foo')
            os.makedirs(d)
            with open(os.path.join(d, 'README.md'), 'w', encoding='utf-8') as fh:
                fh.write(readme)
        return tmp.name

    def test_7_marker_replaced_by_readme_without_h1_links_rewritten(self):
        root = self._root('# foo\n\nIntro [lic](../../LICENSE) and [s](SKILL.md).\n')
        md = 'before\n<!-- include-readme: foo -->\nafter'
        out = hooks.include_readmes(md, root, PAGE, BLOB, DDIR)
        self.assertNotIn('include-readme', out)
        self.assertNotIn('# foo', out)
        self.assertTrue(out.startswith('before\n'))
        self.assertTrue(out.endswith('\nafter'))
        self.assertIn('[lic](' + BLOB + 'LICENSE)', out)
        self.assertIn('[s](' + BLOB + 'skills/foo/SKILL.md)', out)

    def test_8_missing_readme_raises_error_naming_skill(self):
        root = self._root()
        with self.assertRaises(Exception) as ctx:
            hooks.include_readmes('<!-- include-readme: nope -->', root, PAGE, BLOB, DDIR)
        self.assertIn('nope', str(ctx.exception))

    def test_9_non_marker_lines_pass_through(self):
        root = self._root()
        md = 'text <!-- include-readme: foo --> inline\nplain'
        self.assertEqual(hooks.include_readmes(md, root, PAGE, BLOB, DDIR), md)


class RenderAdoptersTests(unittest.TestCase):
    TOTALS = '<!-- adopters: totals -->'
    TABLE = '<!-- adopters: table -->'

    def _data(self, *parts):
        with open(os.path.join(REPO, *parts), encoding='utf-8') as fh:
            return json.load(fh)

    def _basic(self):
        return self._data('tests', 'adopters', 'fixtures', 'basic', 'expected.json')

    def _render(self, data):
        return hooks.render_adopters(self.TOTALS + '\n\n' + self.TABLE, data)

    def test_10_empty_data_shows_empty_line_and_no_kit_table(self):
        data = self._basic()
        data['totals'].update(validatedPublicRepos=0, named=0, archived=0,
                              byKitVersion={}, byHarness={}, byForge={})
        data['named'] = []
        out = self._render(data)
        self.assertIn('No repositories are listed yet.', out)
        self.assertNotIn('Kit version', out)
        self.assertNotIn('|', out)

    def test_11_one_table_row_per_named_entry(self):
        data = self._basic()
        out = hooks.render_adopters(self.TABLE, data).split('\n')
        self.assertEqual(len(out), 2 + len(data['named']))
        for row, entry in zip(out[2:], data['named']):
            self.assertTrue(row.startswith('| [%s](%s) |' % (entry['repo'], entry['url'])), row)

    def test_12_pipe_in_a_cell_is_escaped(self):
        data = self._basic()
        data['named'][0]['ownerType'] = 'a|b'
        row = hooks.render_adopters(self.TABLE, data).split('\n')[2]
        self.assertIn('a\\|b', row)
        self.assertEqual(len(re.findall(r'(?<!\\)\|', row)), 8)

    def test_13_script_in_description_or_repo_is_never_raw(self):
        data = self._basic()
        data['named'][0]['description'] = '<script>alert(1)</script>'
        data['named'][0]['repo'] = '<script>alert(1)</script>'
        out = self._render(data)
        self.assertNotIn('<script', out)
        self.assertIn('&lt;script&gt;', out)

    def test_14_map_keys_lose_quotes_and_angle_brackets(self):
        data = self._basic()
        data['totals']['byKitVersion'] = {'9"<x': 7}
        data['totals']['byHarness'] = {'h"<y': 8}
        out = hooks.render_adopters(self.TOTALS, data).split('\n')
        self.assertIn('| 9__x | 7 |', out)
        self.assertIn('- h__y: 8', out)

    def test_15_non_github_url_renders_no_link(self):
        data = self._basic()
        data['named'] = data['named'][:1]
        data['named'][0]['url'] = 'javascript:alert(1)'
        out = hooks.render_adopters(self.TABLE, data)
        self.assertIn('| example-user/bravo |', out)
        self.assertNotIn('](', out)
        self.assertNotIn('javascript', out)

    def test_16_page_without_markers_and_unknown_marker_unchanged(self):
        data = self._basic()
        for md in ('# Title\n\n| a |\n', '<!-- adopters: nope -->',
                   'text ' + self.TABLE, '  ' + self.TOTALS):
            self.assertEqual(hooks.render_adopters(md, data), md)

    def test_17_featured_rows_show_marker_and_found_shows_dash(self):
        data = self._basic()
        rows = hooks.render_adopters(self.TABLE, data).split('\n')
        self.assertIn('| Featured |', rows[0])
        for row, entry in zip(rows[2:], data['named']):
            cell = row.split(' | ')[-2]
            if entry['listingBasis'] == 'found':
                self.assertEqual(cell, '\u2014')
            else:
                self.assertTrue(cell.startswith('Yes ('), row)
        self.assertTrue(any(e['listingBasis'] == 'found' for e in data['named']))
        self.assertIn('Yes (topic)', '\n'.join(rows))
        self.assertIn('Yes (manifest flag)', '\n'.join(rows))

    def test_18_totals_show_listed_and_featured_counts(self):
        data = self._basic()
        out = hooks.render_adopters(self.TOTALS, data)
        self.assertIn('Listed: 4, featured: 3. Archived: 1.', out)

    def test_19_schema_version_1_input_still_renders(self):
        data = self._basic()
        data['schemaVersion'] = 1
        del data['totals']['featured']
        data['named'] = [e for e in data['named'] if e['listingBasis'] != 'found']
        data['totals']['named'] = len(data['named'])
        out = self._render(data)
        self.assertIn('Listed: 3, featured: 3. Archived: 1.', out)
        self.assertIn('Yes (topic)', out)


if __name__ == '__main__':
    unittest.main()
