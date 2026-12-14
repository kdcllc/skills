"""Unit tests for scripts/site/hooks.py (stdlib only; run with python3 -I).

Set SITE_HOOKS_PATH to load a different hooks file (used for regression proofs).
"""
import importlib.util
import os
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


if __name__ == '__main__':
    unittest.main()
