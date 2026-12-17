"""Regression tests, no remote calls."""
import unittest
from copy import deepcopy
from datetime import datetime, timedelta, timezone
from analyze import estimate, ratio, summarize, GH, IB, SOURCES


def fixture(runner,rep,seconds,success=True):
    start = datetime(2026,1,1,tzinfo=timezone.utc)
    pin = SOURCES['C']
    return dict(id=2*rep+(runner==GH),attempt=1,label=runner,run=rep,
                name=f'C / {rep} / {runner}',status='success' if success else 'failure',
                run_created=(start-timedelta(seconds=10)).isoformat(),
                created=(start-timedelta(seconds=7)).isoformat(),started=start.isoformat(),
                ended=(start+timedelta(seconds=seconds)).isoformat(),commit='test',
                sample=dict(repository=pin[0],sha=pin[1],case='C',rep=rep,runner=runner,commit='test',
                            arch='arm64',macos='26.6.2',xcode='Xcode 26.6\nBuild version 17F113',
                            test_count=1,test_digest='same',suites={'a':{'skipped':[],'failed':[]}},
                            run=rep,attempt=1,success=success,
                            steps=[dict(name='swift_test',seconds=4,code=0)]))

class Audit(unittest.TestCase):
    def test_minutes(self):
        self.assertEqual([estimate(x,GH) for x in (1,59,60,61,120)], [62,62,62,124,124])
        self.assertEqual(estimate(105,IB,15),80)
        self.assertEqual(estimate(105,IB,16),120)

    def test_failures(self):
        rows=[fixture(GH,1,121),fixture(IB,1,49),fixture(GH,2,130),fixture(IB,2,21,False)]
        r,s=summarize(rows,True)
        self.assertEqual(s['C']['valid_rounds'],[1])
        self.assertEqual(s['C'][IB]['usd_per_1k_plus_0'],80)
        self.assertEqual(s['C'][GH]['usd_per_1k_plus_0'],186)
        self.assertEqual(s['C']['wait_s']['ratio_of_medians'],131/59)
        self.assertAlmostEqual(s['C']['job_s']['factor'],121/49)
        self.assertRaises(ValueError,summarize,rows+rows,True)
        self.assertRaises(ValueError,summarize,rows)
        mismatch=deepcopy(rows)
        mismatch[1]['sample']['test_digest']='other'
        self.assertEqual(summarize(mismatch,True)[1],{})

    def test_interval(self):
        self.assertEqual(ratio([0]*10)['ci95'],[1.,1.])
        self.assertIsNone(ratio([]))
        self.assertNotIn('ci95',ratio([1.]))

if __name__=='__main__': unittest.main()
