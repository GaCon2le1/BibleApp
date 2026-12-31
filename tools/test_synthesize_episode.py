import pathlib, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from synthesize_episode import parse_script


def speak(text):
    return ("speak", text)


def pause(seconds):
    return ("pause", seconds)


class ParseScriptTests(unittest.TestCase):
    def test_blank_lines_separate_paragraphs(self):
        self.assertEqual(parse_script("One.\n\nTwo.\n\n\nThree."),
                         [speak("One."), speak("Two."), speak("Three.")])

    def test_lines_in_a_paragraph_are_joined_with_a_space(self):
        self.assertEqual(parse_script("One\ncontinues.\n\nTwo."),
                         [speak("One continues."), speak("Two.")])

    def test_break_tag_on_its_own_line_is_a_pause(self):
        text = 'Before.\n\n<break time="3s" />\n\nAfter.'
        self.assertEqual(parse_script(text), [speak("Before."), pause(3.0), speak("After.")])

    def test_break_tag_directly_after_text_still_splits(self):
        text = 'Before.\n<break time="1.5s" />\nAfter.'
        self.assertEqual(parse_script(text), [speak("Before."), pause(1.5), speak("After.")])

    def test_inline_break_tag_is_not_read_aloud(self):
        self.assertEqual(parse_script('Wait <break time="2s" /> for it.'),
                         [speak("Wait for it.")])

    def test_empty_script_has_nothing_to_say(self):
        self.assertEqual(parse_script("  \n\n"), [])


if __name__ == "__main__":
    unittest.main()
