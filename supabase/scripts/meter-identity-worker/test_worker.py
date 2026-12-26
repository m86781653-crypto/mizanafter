import csv
import io
import unittest

from PIL import Image, ImageDraw, ImageFont

from worker import read_serial, recognized_serial, recognized_reading, read_observation


def tsv(*lines):
    buf = io.StringIO()
    out = csv.writer(buf, delimiter="\t")
    out.writerow(("level", "page_num", "block_num", "par_num", "line_num", "conf", "text"))
    for index, words in enumerate(lines, 1):
        for word, confidence in words:
            out.writerow((5, 1, 1, 1, index, confidence, word))
    return buf.getvalue()


class MeterSerialTests(unittest.TestCase):
    def test_labeled_serial_only(self):
        self.assertEqual(recognized_serial(tsv([("S/N:", 95), ("BILL-090", 94)], [("125.71", 99)])), "BILL090")
        self.assertIsNone(recognized_serial(tsv([("BILL090", 95)])))

    def test_ambiguous_incomplete_and_low_confidence(self):
        self.assertIsNone(recognized_serial(tsv([("SN:", 95), ("A001", 95)], [("SN:", 95), ("A002", 95)])))
        self.assertIsNone(recognized_serial(tsv([("SN:", 95), ("A001", 69)])))
        self.assertIsNone(recognized_serial(tsv([("SN:", 95)])))

    def test_numeric_extraction_is_independent_and_fail_closed(self):
        self.assertEqual(recognized_reading(tsv([("S/N:", 95), ("12345", 95)], [("READING:", 95), ("000125.71", 99)])), "000125.71")
        self.assertIsNone(recognized_reading(tsv([("125.71", 99)])))
        self.assertIsNone(recognized_reading(tsv([("READING:", 99), ("125.71", 99)], [("999", 98)])))
        self.assertIsNone(recognized_reading(tsv([("125.71", 99)], [("125.72", 98)])))
        self.assertIsNone(recognized_reading(tsv([("READING:", 99), ("5", 69)])))
        self.assertIsNone(recognized_reading(tsv([("S/N:", 95), ("12345", 95)])))

    def test_real_ocr_on_synthetic_labeled_image(self):
        image = Image.new("RGB", (850, 220), "white")
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 54)
        draw = ImageDraw.Draw(image)
        draw.text((24, 20), "SERIAL: METER-90816", fill="black", font=font)
        draw.text((24, 120), "READING: 12345.67", fill="black", font=font)
        data = io.BytesIO()
        image.save(data, format="PNG")
        self.assertEqual(read_observation(data.getvalue()), {"serial": "METER90816", "reading": "12345.67"})


if __name__ == "__main__":
    unittest.main()
