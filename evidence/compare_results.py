import collections
import json
from pathlib import Path
import re

root = Path(__file__).resolve().parent
results = {}
for suite in ('python', 'classic'):
    arms = {}
    for arm in ('base', 'head'):
        tests = {}
        output = (root / f'{arm}-{suite}.log').read_text()
        summary = re.search(r'Test results: Ran (\d+), Failed (\d+)\.' if suite == 'python' else r'Total=(\d+), Passed=\d+, Failed=(\d+),', output)
        assert summary, f'{arm}-{suite} has no terminal summary'
        for line in output.splitlines():
            match = re.match(r'^\s*(\S+):\s*((?:==> )?(?:Passed|Failed|Not Implemented).*)$', line)
            if match:
                name, status = match.groups()
                assert name not in tests, name
                tests[name] = status
        assert len(tests) == int(summary[1]), (arm, suite, len(tests), summary[1])
        assert sum('Failed' in value for value in tests.values()) == int(summary[2])
        arms[arm] = tests
        (root / f'{arm}-{suite}-ids.tsv').write_text('test\tresult\n' + ''.join(f'{name}\t{status}\n' for name, status in sorted(tests.items())))
    base, head = arms['base'], arms['head']
    results[suite] = {
        'base_total': len(base), 'head_total': len(head),
        'base_failed': sorted(k for k, v in base.items() if 'Failed' in v),
        'head_failed': sorted(k for k, v in head.items() if 'Failed' in v),
        'base_status_counts': dict(collections.Counter(base.values())),
        'head_status_counts': dict(collections.Counter(head.values())),
        'base_pass_head_fail': sorted(k for k in base.keys() & head.keys() if base[k].startswith('Passed') and 'Failed' in head[k]),
        'added': sorted(head.keys() - base.keys()),
        'removed': sorted(base.keys() - head.keys()),
    }
(root / 'comparison.json').write_text(json.dumps(results, indent=2) + '\n')
print(json.dumps(results, indent=2))
assert all(not row['base_pass_head_fail'] and not row['removed'] for row in results.values())
