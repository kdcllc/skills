"""MkDocs hooks for the kdcllc/skills site.

Pure functions (standard library only) so they can be imported and tested
without mkdocs installed:

  include_readmes(markdown, repo_root, page_repo_path, blob_base, docs_dir_rel)
  rewrite_links(markdown, src_repo_path, page_repo_path, blob_base, docs_dir_rel)
  render_adopters(markdown, data)

on_page_markdown() is the MkDocs entry point. It applies the first two to every
page and render_adopters to pages that contain an adopters marker.
"""
import html
import json
import os
import posixpath
import re
import urllib.parse

_FENCE = re.compile(r'^\s*(`{3,}|~{3,})')
_LINK = re.compile(
    r'(!?\[(?:[^\[\]]|\[[^\]]*\])*\]\()(<[^>]*>|[^)\s]+)((?:\s+"[^"]*")?\))'
)
_MARKER = re.compile(r'^<!-- include-readme: ([a-z0-9-]+) -->$')
_SCHEME = re.compile(r'^[a-z][a-z0-9+.-]*:', re.I)
_ADOPTERS_TOTALS = '<!-- adopters: totals -->'
_ADOPTERS_TABLE = '<!-- adopters: table -->'
_ADOPTERS_EMPTY = ('No repositories are listed yet. '
                   'Add yours with the steps below.')


def _error(message):
    """Build a build-failing error; PluginError when mkdocs is importable."""
    try:
        from mkdocs.exceptions import PluginError
        return PluginError(message)
    except ImportError:
        return RuntimeError(message)


def _fix_target(target, src, page, blob, ddir):
    if target.startswith('<') and target.endswith('>'):
        target = target[1:-1]
    if target.startswith(blob + ddir + '/'):
        repo_path = target[len(blob):]
        path, _, anchor = repo_path.partition('#')
        rel = posixpath.relpath(path, posixpath.dirname(page))
        return rel + ('#' + anchor if anchor else '')
    if _SCHEME.match(target) or target.startswith('#'):
        return target
    path, _, anchor = target.partition('#')
    resolved = posixpath.normpath(posixpath.join(posixpath.dirname(src), path))
    if path.endswith('/'):
        resolved += '/'
    suffix = ('#' + anchor) if anchor else ''
    if resolved == ddir or resolved.startswith(ddir + '/'):
        rel = posixpath.relpath(resolved, posixpath.dirname(page))
        if resolved.endswith('/'):
            rel += '/'
        return rel + suffix
    return blob + resolved + suffix


def rewrite_links(markdown, src_repo_path, page_repo_path, blob_base, docs_dir_rel):
    out = []
    fence = None
    for line in markdown.split('\n'):
        m = _FENCE.match(line)
        if fence:
            if m and m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence):
                fence = None
            out.append(line)
            continue
        if m:
            fence = m.group(1)
            out.append(line)
            continue
        spans = [(c.start(), c.end()) for c in re.finditer(r'(`+)[^`]*?\1', line)]

        def repl(mm, spans=spans):
            pos = mm.start(2)
            if any(a <= pos < b for a, b in spans):
                return mm.group(0)
            fixed = _fix_target(mm.group(2), src_repo_path, page_repo_path,
                                blob_base, docs_dir_rel)
            return mm.group(1) + fixed + mm.group(3)

        out.append(_LINK.sub(repl, line))
    return '\n'.join(out)


def include_readmes(markdown, repo_root, page_repo_path, blob_base, docs_dir_rel):
    out = []
    for line in markdown.split('\n'):
        m = _MARKER.match(line)
        if not m:
            out.append(line)
            continue
        name = m.group(1)
        path = os.path.join(repo_root, 'skills', name, 'README.md')
        if not os.path.isfile(path):
            raise _error('include-readme: missing README for skill %s (%s)' % (name, path))
        with open(path, encoding='utf-8') as fh:
            lines = fh.read().split('\n')
        if lines and lines[0].startswith('# '):
            lines = lines[1:]
        out.append(rewrite_links('\n'.join(lines), 'skills/%s/README.md' % name,
                                 page_repo_path, blob_base, docs_dir_rel))
    return '\n'.join(out)


def _cell(value):
    """Escape an untrusted value for a table cell, list item or link text."""
    text = html.escape(str(value), quote=True)
    # Backslashes and brackets could undo the pipe escape or form a link.
    for char, entity in (('\\', '&#92;'), ('[', '&#91;'), (']', '&#93;')):
        text = text.replace(char, entity)
    text = text.replace('|', '\\|')
    return text.replace('\r\n', ' ').replace('\r', ' ').replace('\n', ' ')


def _key(value):
    return _cell(re.sub(r'[^A-Za-z0-9._ -]', '_', str(value)))


_FEATURED_LABELS = {
    'manifest-flag': 'Yes (manifest flag)',
    'topic': 'Yes (topic)',
    'issue': 'Yes (issue)',
}


def _featured_count(data):
    # schemaVersion 1 files have no totals.featured: derive it from the basis.
    if 'featured' in data['totals']:
        return data['totals']['featured']
    return sum(1 for e in data['named'] if e['listingBasis'] in _FEATURED_LABELS)


def _featured_cell(entry):
    return _FEATURED_LABELS.get(entry['listingBasis'], '\u2014')


def _totals_block(data):
    totals = data['totals']
    out = [
        '**%s** public repositories run agent-kit (data last changed %s; '
        'refreshed weekly).' % (_cell(totals['validatedPublicRepos']),
                               _cell(data['generatedAt'])),
        '',
        'Listed: %s, featured: %s. Archived: %s.' % (
            _cell(totals['named']), _cell(_featured_count(data)),
            _cell(totals['archived'])),
    ]
    if totals['byKitVersion']:
        out += ['', '| Kit version | Repositories |', '| --- | --- |']
        out += ['| %s | %s |' % (_key(k), _cell(v))
                for k, v in totals['byKitVersion'].items()]
    if totals['byHarness']:
        out += ['', 'Repositories per harness:', '']
        out += ['- %s: %s' % (_key(k), _cell(v))
                for k, v in totals['byHarness'].items()]
    return out


def _repo_link(entry):
    text = _cell(entry['repo'])
    url = str(entry['url'])
    if not url.startswith('https://github.com/'):
        return text
    # Percent-encode anything that could end the Markdown link early.
    return '[%s](%s)' % (text, urllib.parse.quote(url, safe=':/'))


def _table_block(data):
    if not data['named']:
        return [_ADOPTERS_EMPTY]
    out = [
        '| Repository | Owner type | Stars | Kit version | Harnesses '
        '| Featured | First seen |',
        '| --- | --- | --- | --- | --- | --- | --- |',
    ]
    for entry in data['named']:
        cells = [
            _repo_link(entry),
            _cell(entry['ownerType']),
            _cell(entry['stars']),
            _cell(entry['kitVersion']),
            _cell(', '.join(entry['harnesses'])),
            _featured_cell(entry),
            _cell(entry['firstSeen']),
        ]
        out.append('| %s |' % ' | '.join(cells))
    return out


def render_adopters(markdown, data):
    """Replace the adopters marker lines with content from the data file."""
    blocks = {_ADOPTERS_TOTALS: _totals_block, _ADOPTERS_TABLE: _table_block}
    out = []
    for line in markdown.split('\n'):
        if line in blocks:
            out.extend(blocks[line](data))
        else:
            out.append(line)
    return '\n'.join(out)


def on_page_markdown(markdown, page, config, files):
    root = os.path.dirname(config['config_file_path'])
    ddir = os.path.relpath(config['docs_dir'], root).replace(os.sep, '/')
    blob = config['repo_url'].rstrip('/') + '/blob/master/'
    page_path = ddir + '/' + page.file.src_uri
    md = include_readmes(markdown, root, page_path, blob, ddir)
    md = rewrite_links(md, page_path, page_path, blob, ddir)
    lines = md.split('\n')
    if _ADOPTERS_TOTALS not in lines and _ADOPTERS_TABLE not in lines:
        return md
    # Rendered last, so link rewriting never touches values from the data file.
    path = os.path.join(root, 'docs', 'data', 'adopters.json')
    try:
        with open(path, encoding='utf-8') as fh:
            return render_adopters(md, json.load(fh))
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        raise _error('adopters: missing or invalid data file %s (%r)' % (path, exc))
