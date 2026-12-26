import unittest

from make_subset import metadata, sample, wanted


def paper(categories="cs.CL", created="Mon, 1 Jan 2018 00:00:00 GMT", paper_id="1"):
    return {"id": paper_id, "categories": categories, "title": "A\n  title", "abstract": " Text\n here ",
            "authors": "A. Author", "versions": [{"created": created}]}


class SubsetTest(unittest.TestCase):
    def test_keeps_any_listed_category(self):
        self.assertTrue(wanted(paper("math.ST cs.LG")))
        self.assertFalse(wanted(paper("cs.CV")))

    def test_uses_the_first_version_year(self):
        self.assertFalse(wanted(paper(created="Thu, 31 Dec 2015 23:59:59 GMT")))

    def test_sample_is_repeatable_whatever_the_input_order(self):
        papers = [paper(paper_id=str(i)) for i in range(20)]
        first, matched = sample(papers, 5)
        self.assertEqual(matched, 20)
        self.assertEqual(len(first), 5)
        self.assertEqual(first, sample(reversed(papers), 5)[0])

    def test_cleans_wrapped_lines(self):
        self.assertEqual(metadata(paper())["title"], "A title")
        self.assertEqual(metadata(paper())["abstract"], "Text here")


if __name__ == "__main__":
    unittest.main()
