import unittest

from engine.align_podcast import intervals, targets, LABEL


class AlignmentChecks(unittest.TestCase):
    def test_inter_sentence_delimiters_and_normalization(self):
        ids, spans = targets(["It’s here!", "Café 2?"])
        self.assertEqual(ids, [LABEL[c] for c in "IT'S|HERE|CAFE|TWO"])
        self.assertEqual(spans, [(0, 8), (10, 17)])

    def test_acoustic_anchors_and_gaps(self):
        spans = [(0, 1), (2, 3), (4, 5)]
        result = intervals(spans, [3, 14, 25, 37, 140, 150], [5, 16, 28, 40, 143, 151], 3.1)
        self.assertEqual(result, [[0, 0.4], [0.4, 0.99], [2.7, 3.1]])

    def test_unknown_speech_does_not_shift_surrounding_sentences(self):
        self.assertEqual(intervals([None], [], [], 4.0), [])
        result = intervals([(0, 0), None, (1, 1)], [10, 100], [15, 109], 3.0)
        self.assertEqual(result, [[0.1, 0.49], [0.49, 1.9], [1.9, 2.37]])
