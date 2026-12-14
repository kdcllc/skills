"""MkDocs hooks for the kdcllc/skills site.

Pure functions (standard library only) so they can be imported and tested
without mkdocs installed:

  include_readmes(markdown, repo_root, page_repo_path, blob_base, docs_dir_rel)
  rewrite_links(markdown, src_repo_path, page_repo_path, blob_base, docs_dir_rel)

on_page_markdown() is the MkDocs entry point and applies both to every page.
"""
import os
import posixpath
import re

_FENCE = re.compile(r'^\s*(`{3,}|~{3,})')
_LINK = re.compile(
    r'(!?\[(?:[^\[\]]|\[[^\]]*\])*\]\()(<[^>]*>|[^)\s]+)((?:\s+"[^"]*")?\))'
)
_MARKER = re.compile(r'^<!-- include-readme: ([a-z0-9-]+) -->$')
_SCHEME = re.compile(r'^[a-z][a-z0-9+.-]*:', re.I)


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


def on_page_markdown(markdown, page, config, files):
    root = os.path.dirname(config['config_file_path'])
    ddir = os.path.relpath(config['docs_dir'], root).replace(os.sep, '/')
    blob = config['repo_url'].rstrip('/') + '/blob/master/'
    page_path = ddir + '/' + page.file.src_uri
    md = include_readmes(markdown, root, page_path, blob, ddir)
    return rewrite_links(md, page_path, page_path, blob, ddir)
