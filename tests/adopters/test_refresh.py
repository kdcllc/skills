"""Tests for scripts/adopters/refresh.py (stdlib only; run via tests/adopters/run.sh).

Every case runs the script as a subprocess. The contract is scripts/adopters/README.md.
"""
import base64
import copy
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
SCRIPT = os.path.join(REPO, 'scripts', 'adopters', 'refresh.py')
BASIC = os.path.join(HERE, 'fixtures', 'basic')
EDGE = os.path.join(HERE, 'fixtures', 'edge')
DATE = '2026-12-28'
WARNING = ('::warning::Code search returned no results with GITHUB_TOKEN; '
           'set the ADOPTERS_SEARCH_TOKEN secret.')
CLOSED = 'http://127.0.0.1:9'


def read(*parts):
    with open(os.path.join(*parts), encoding='utf-8') as fh:
        return fh.read()


def run(*args, **tokens):
    """Run the script; only the tokens passed as keywords are set."""
    env = {'PATH': os.environ.get('PATH', ''), 'https_proxy': CLOSED, 'HTTPS_PROXY': CLOSED}
    env.update(tokens)
    return subprocess.run([sys.executable, '-I', SCRIPT] + list(args), cwd=REPO, env=env,
                          capture_output=True, text=True, timeout=60)


class Case(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = tmp.name
        self.data = os.path.join(self.tmp, 'adopters.json')
        self.optout = self.write('optout.txt', '')

    def write(self, name, text):
        path = os.path.join(self.tmp, name)
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(text)
        return path

    def refresh(self, fixtures, optout=None, date=DATE, **tokens):
        return run('--data', self.data, '--optout', optout or self.optout,
                   '--fixtures', fixtures, '--date', date, **tokens)

    def document(self, fixtures, **kwargs):
        result = self.refresh(fixtures, **kwargs)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(read(self.data))

    def names(self, document):
        return [entry['repo'] for entry in document['named']]

    def edge(self, case):
        return os.path.join(EDGE, case)


class BasicFixtureTests(Case):
    def setUp(self):
        super().setUp()
        shutil.copy(os.path.join(BASIC, 'data-before.json'), self.data)
        self.optout = os.path.join(BASIC, 'optout.txt')

    def test_reproduces_expected_and_second_run_is_unchanged(self):
        first = self.refresh(BASIC)
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertIn('written', first.stdout)
        self.assertEqual(read(self.data), read(BASIC, 'expected.json'))
        os.utime(self.data, ns=(1_000_000_000, 1_000_000_000))
        second = self.refresh(BASIC, date='2027-01-04')
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertIn('unchanged', second.stdout)
        self.assertEqual(os.stat(self.data).st_mtime_ns, 1_000_000_000)
        self.assertEqual(read(self.data), read(BASIC, 'expected.json'))

    def test_first_seen_is_carried_forward_and_new_entries_get_run_date(self):
        seen = {e['repo']: e['firstSeen'] for e in self.document(BASIC)['named']}
        self.assertEqual(seen['example-user/bravo'], '2026-10-01')
        self.assertEqual(seen['example-org/alpha'], DATE)

    def test_451_and_bare_403_drop_the_candidate_without_retry(self):
        # Both fixtures answer 200 on a second attempt, so a retry would admit them.
        document = self.document(BASIC)
        self.assertEqual(document['totals']['validatedPublicRepos'], 5)
        self.assertNotIn('example-org/legal-block', self.names(document))
        self.assertNotIn('example-org/forbidden', self.names(document))

    def test_archived_repo_is_counted_and_never_named(self):
        document = self.document(BASIC)
        self.assertEqual(document['totals']['archived'], 1)
        self.assertEqual(document['totals']['byKitVersion']['1.0.0'], 1)
        self.assertNotIn('example-org/echo', self.names(document))

    def test_removal_issue_does_not_list_the_repo(self):
        # a removal issue is no candidate source; only the opt-out file removes a repo
        self.assertNotIn('example-user/removal', self.names(self.document(BASIC)))

    def test_validated_repo_without_opt_in_is_listed_as_found(self):
        document = self.document(BASIC)
        found = [e for e in document['named'] if e['listingBasis'] == 'found']
        self.assertEqual([e['repo'] for e in found], ['example-org/delta'])
        self.assertEqual(found[0]['url'], 'https://github.com/example-org/delta')
        self.assertEqual(document['schemaVersion'], 2)
        totals = document['totals']
        self.assertEqual(totals['named'], totals['validatedPublicRepos'] - totals['archived'])

    def test_featured_sort_before_found_even_with_fewer_stars(self):
        named = self.document(BASIC)['named']
        self.assertEqual([e['listingBasis'] for e in named],
                         ['topic', 'manifest-flag', 'issue', 'found'])
        self.assertGreater(named[-1]['stars'], named[0]['stars'])

    def test_totals_featured_counts_opted_in_entries_after_named(self):
        totals = self.document(BASIC)['totals']
        self.assertEqual(totals['featured'], 3)
        keys = list(totals)
        self.assertEqual(keys[keys.index('named') + 1], 'featured')

    def test_summary_line_reports_featured(self):
        self.assertIn('featured 3', self.refresh(BASIC).stdout)

    def test_schema_version_1_data_before_still_refreshes(self):
        before = json.loads(read(BASIC, 'data-before.json'))
        self.assertEqual(before['schemaVersion'], 1)
        self.assertNotIn('featured', before['totals'])
        self.assertEqual(self.refresh(BASIC).returncode, 0)
        self.assertEqual(read(self.data), read(BASIC, 'expected.json'))


class DropRuleTests(Case):
    def setUp(self):
        super().setUp()
        self.optout = self.write('optout.txt', '# list\nExample-ORG/Opted-OUT  # case differs\n')

    def test_every_drop_rule_and_unknown_forge(self):
        document = self.document(self.edge('drops'))
        for name in ('example-org/fork', 'example-org/private', 'example-org/opted-out',
                     'kdcllc/skills', 'example-org/wrong-kit', 'example-org/no-manifest',
                     'example-org/bad-version', 'example-org/bad-harness', 'example-org/bad-date'):
            with self.subTest(rule=name):
                self.assertNotIn(name, self.names(document))
        self.assertEqual(self.names(document), ['example-org/bad-forge'])
        self.assertEqual(document['totals']['validatedPublicRepos'], 1)
        self.assertEqual(document['totals']['byForge'], {'unknown': 1})

    def test_missing_optout_file_exits_2_and_writes_nothing(self):
        result = self.refresh(self.edge('drops'), optout=os.path.join(self.tmp, 'absent.txt'))
        self.assertEqual(result.returncode, 2)
        self.assertFalse(os.path.exists(self.data))


class ClassificationTests(Case):
    def test_listing_basis_precedence_and_found(self):
        document = self.document(self.edge('basis'))
        basis = {e['repo']: e['listingBasis'] for e in document['named']}
        # the string "true" is not an opt-in; a pull request is not an issue
        self.assertEqual(basis, {'example-org/alpha': 'manifest-flag',
                                 'example-org/Bravo': 'topic',
                                 'example-org/charlie': 'issue',
                                 'example-org/string-flag': 'found'})
        self.assertEqual(document['totals']['validatedPublicRepos'], 4)
        self.assertEqual(document['totals']['featured'], 3)

    def test_equal_stars_sort_by_repo_ignoring_case(self):
        # featured first, then found; each group by repo, ignoring case, at equal stars
        self.assertEqual(self.names(self.document(self.edge('basis'))),
                         ['example-org/alpha', 'example-org/Bravo', 'example-org/charlie',
                          'example-org/string-flag'])

    def test_first_seen_follows_a_renamed_registry_entry(self):
        expected = json.loads(read(BASIC, 'data-before.json'))
        entry = expected['named'][0]
        entry['repo'] = 'example-org/old-name'
        entry['url'] = 'https://github.com/example-org/old-name'
        self.write('adopters.json', json.dumps(expected))
        named = self.document(self.edge('rename'))['named']
        self.assertEqual([(e['repo'], e['firstSeen']) for e in named],
                         [('example-org/new-name', '2026-10-01')])

    def test_full_page_of_results_reads_the_next_page(self):
        self.assertEqual(self.names(self.document(self.edge('pages'))), ['example-org/page-two'])


class ExitCodeTests(Case):
    def test_live_mode_without_token_exits_2(self):
        result = run('--data', self.data, '--optout', self.optout)
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn('ADOPTERS_SEARCH_TOKEN', result.stderr)
        self.assertFalse(os.path.exists(self.data))

    def test_check_with_another_flag_exits_2(self):
        good = os.path.join(BASIC, 'expected.json')
        for flag, value in (('--data', self.data), ('--optout', self.optout),
                            ('--fixtures', BASIC), ('--date', DATE)):
            with self.subTest(flag=flag):
                self.assertEqual(run('--check', good, flag, value).returncode, 2)

    def test_bad_date_exits_2(self):
        self.assertEqual(self.refresh(BASIC, date='2026-13-01').returncode, 2)
        self.assertFalse(os.path.exists(self.data))

    def assert_fails_untouched(self, case):
        before = read(BASIC, 'data-before.json')
        self.write('adopters.json', before)
        result = self.refresh(self.edge(case))
        self.assertEqual(result.returncode, 3, result.stdout + result.stderr)
        self.assertEqual(read(self.data), before)

    def test_500_on_all_three_attempts_exits_3(self):
        self.assert_fails_untouched('error-500')

    def test_retry_after_over_120_exits_3(self):
        self.assert_fails_untouched('retry-after-121')

    def test_third_attempt_and_retry_after_120_still_succeed(self):
        for case in ('recovers', 'retry-after-120'):
            with self.subTest(case=case):
                self.assertEqual(self.names(self.document(self.edge(case))), ['example-org/retry'])


class WarningTests(Case):
    def test_github_token_with_empty_code_searches_warns(self):
        result = self.refresh(self.edge('zero'), GITHUB_TOKEN='dummy-gh-value')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(WARNING, result.stdout.splitlines())
        self.assertNotIn('dummy-gh-value', result.stdout + result.stderr)

    def test_search_token_or_results_print_no_warning(self):
        with_search = self.refresh(self.edge('zero'), ADOPTERS_SEARCH_TOKEN='x', GITHUB_TOKEN='y')
        with_results = self.refresh(self.edge('pages'), GITHUB_TOKEN='y')
        for result in (with_search, with_results):
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn('::warning::', result.stdout)


class CheckTests(Case):
    def check(self, document):
        path = self.write('candidate.json', json.dumps(document))
        return run('--check', path)

    def test_valid_files_pass(self):
        # data-before.json is a valid schemaVersion 1 file, expected.json a version 2 file
        for name in ('expected.json', 'data-before.json'):
            with self.subTest(file=name):
                result = run('--check', os.path.join(BASIC, name))
                self.assertEqual(result.returncode, 0, result.stdout)

    def test_v1_rules_still_apply_to_a_v1_file(self):
        good = json.loads(read(BASIC, 'data-before.json'))
        for name, mutate, expect in (
            ('found basis', lambda d: d['named'][0].update(listingBasis='found'), 'listingBasis'),
            ('featured total', lambda d: d['totals'].update(featured=1), 'keys must be exactly'),
            ('v2 method', lambda d: d.update(method=json.loads(
                read(BASIC, 'expected.json'))['method']), 'method'),
        ):
            with self.subTest(rule=name):
                document = copy.deepcopy(good)
                mutate(document)
                result = self.check(document)
                self.assertEqual(result.returncode, 1)
                self.assertIn(expect, result.stdout)

    def test_featured_first_holds_at_equal_stars(self):
        document = json.loads(read(BASIC, 'expected.json'))
        found = document['named'][-1]
        featured = document['named'][0]
        found.update(stars=featured['stars'], repo='a-org/aaa', url='https://github.com/a-org/aaa')
        document['named'] = [found, featured] + document['named'][1:-1]
        result = self.check(document)
        self.assertEqual(result.returncode, 1)
        self.assertIn('featured first', result.stdout)

    def test_unknown_schema_version_is_rejected(self):
        for version in (0, 3, True, '2'):
            with self.subTest(version=version):
                document = json.loads(read(BASIC, 'expected.json'))
                document['schemaVersion'] = version
                result = self.check(document)
                self.assertEqual(result.returncode, 1)
                self.assertIn('schemaVersion', result.stdout)

    def test_one_broken_file_per_rule_fails(self):
        good = json.loads(read(BASIC, 'expected.json'))

        def key_order(d):
            d['totals'] = dict(reversed(list(d['totals'].items())))

        def wrong_type(d):
            d['named'][0]['stars'] = '30'

        def boolean_count(d):
            d['totals']['archived'] = True

        def basis(d):
            d['named'][0]['listingBasis'] = 'manual'

        def order(d):
            d['named'].reverse()

        def featured_after_found(d):
            d['named'].append(d['named'].pop(0))
            d['named'].sort(key=lambda e: e['listingBasis'] != 'found')

        def featured_total(d):
            d['totals']['featured'] += 1

        def featured_missing(d):
            del d['totals']['featured']

        def old_v1_method(d):
            d['method'] = json.loads(read(BASIC, 'data-before.json'))['method']

        for mutate, expect in ((key_order, 'keys must be exactly'), (wrong_type, 'stars'),
                               (boolean_count, 'archived'), (basis, 'listingBasis'),
                               (order, 'not sorted'),
                               (featured_after_found, 'featured first'),
                               (featured_total, 'totals.featured'),
                               (featured_missing, 'keys must be exactly'),
                               (old_v1_method, 'method')):
            with self.subTest(rule=mutate.__name__):
                document = copy.deepcopy(good)
                mutate(document)
                result = self.check(document)
                self.assertEqual(result.returncode, 1)
                self.assertIn(expect, result.stdout)

    def test_invalid_json_exits_1_and_missing_file_exits_2(self):
        self.assertEqual(run('--check', self.write('broken.json', '{')).returncode, 1)
        self.assertEqual(run('--check', os.path.join(self.tmp, 'absent.json')).returncode, 2)


class CrossTaskContractTests(Case):
    def form_field(self, field_id):
        blocks = re.split(r'(?m)^  - type: ', read(REPO, '.github', 'ISSUE_TEMPLATE', 'adopter.yml'))
        found = [b for b in blocks if re.search(r'(?m)^    id: %s$' % field_id, b)]
        self.assertEqual(len(found), 1, field_id)
        label = re.search(r'(?m)^      label: (.+)$', found[0]).group(1)
        return label, re.findall(r'(?m)^        - (.+)$', found[0])

    def test_issue_form_labels_and_options_match_the_parser(self):
        action_label, options = self.form_field('action')
        repo_label, _ = self.form_field('repository')
        self.assertEqual(repo_label, 'Repository')
        self.assertEqual(options, ['List my repository', 'Remove my repository'])
        manifest = base64.b64encode(json.dumps({
            'kit': 'agent-kit', 'kitVersion': '1.0.0', 'installedAt': DATE,
            'harnesses': ['codex'], 'primary': 'codex'}).encode()).decode()
        for option, expected in zip(options, (['example-org/a'], ['example-org/a'])):
            with self.subTest(option=option):
                body = '### %s\n\n%s\n\n### %s\n\nexample-org/a' % (
                    action_label, option, repo_label)
                table = {
                    'GET /repos/kdcllc/skills/issues?labels=adopter-approved&state=all'
                    '&per_page=100&page=1': {'status': 200, 'body': [{'body': body}]},
                    'GET /repos/example-org/a': {'status': 200, 'body': {
                        'full_name': 'example-org/a', 'private': False, 'fork': False,
                        'owner': {'type': 'User'}, 'stargazers_count': 1, 'topics': []}},
                    'GET /repos/example-org/a/contents/orchestration-kit.manifest.json': {
                        'status': 200, 'body': {'encoding': 'base64', 'content': manifest}},
                }
                self.write('responses.json', json.dumps(table))
                named = self.document(self.tmp)['named']
                self.assertEqual([e['repo'] for e in named], expected)
                # only "List my repository" is an opt-in; a removal issue leaves it found
                self.assertEqual(named[0]['listingBasis'],
                                 'issue' if option == 'List my repository' else 'found')

    def test_refresh_workflow_triggers_order_and_permissions(self):
        try:
            import yaml
        except ImportError:
            self.fail('PyYAML is required to parse .github/workflows/adopters.yml (install pyyaml)')
        workflow = yaml.safe_load(read(REPO, '.github', 'workflows', 'adopters.yml'))
        # YAML 1.1 reads the bare key `on` as the boolean True.
        triggers = workflow.get('on', workflow.get(True))
        self.assertIn('schedule', triggers)
        for name in ('push', 'pull_request', 'pull_request_target'):
            self.assertNotIn(name, triggers)

        jobs = workflow['jobs']
        refresh, build = jobs['refresh'], jobs['build']

        def script(job):
            text = '\n'.join(step.get('run', '') for step in job['steps'])
            return '\n'.join(l for l in text.splitlines() if not l.lstrip().startswith('#'))

        refresh_run = script(refresh)
        self.assertIn('refresh.py --check', refresh_run)
        self.assertIn('pr create', refresh_run)
        self.assertLess(refresh_run.index('refresh.py --check'), refresh_run.index('pr create'))
        self.assertNotRegex(refresh_run, r'\bpip3?\s+install\b')
        self.assertNotRegex(refresh_run, r'\bmkdocs\b')

        def writes(permissions):
            if isinstance(permissions, str):
                return [permissions] if 'write' in permissions else []
            return [k for k, v in (permissions or {}).items() if v == 'write']

        self.assertEqual(writes(workflow.get('permissions')), [])
        self.assertEqual(sorted(writes(refresh['permissions'])), ['contents', 'pull-requests'])
        for name, job in jobs.items():
            if name != 'refresh':
                self.assertEqual(writes(job.get('permissions')), [], name)

        needs = build['needs']
        self.assertEqual([needs] if isinstance(needs, str) else needs, ['refresh'])
        self.assertNotIn('permissions', build)
        self.assertIn('mkdocs build --strict', script(build))

        checkouts = [step for job in jobs.values() for step in job['steps']
                     if step.get('uses', '').startswith('actions/checkout@')]
        self.assertEqual(len(checkouts), 2)
        for step in checkouts:
            self.assertIs(step.get('with', {}).get('persist-credentials'), False)


if __name__ == '__main__':
    unittest.main()
