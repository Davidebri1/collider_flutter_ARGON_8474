# Builds a one-page PDF with three lines of text, so the Documents editor can be
# tested against a real file. Writes it into the served build folder; delete it after.
import pathlib

stream = b"\n".join([
    b"BT /F1 22 Tf 72 700 Td (Collider PDF probe) Tj ET",
    b"BT /F1 13 Tf 72 668 Td (Opened by the Documents editor.) Tj ET",
    b"BT /F1 13 Tf 72 646 Td (Second line of the probe document.) Tj ET",
]) + b"\n"

objs = [
    b"<< /Type /Catalog /Pages 2 0 R >>",
    b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
    b"<< /Length " + str(len(stream)).encode() + b" >>\nstream\n" + stream + b"endstream",
    b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
]

out = bytearray(b"%PDF-1.4\n")
offsets = []
for i, o in enumerate(objs, start=1):
    offsets.append(len(out))
    out += str(i).encode() + b" 0 obj\n" + o + b"\nendobj\n"

xref_at = len(out)
out += b"xref\n0 " + str(len(objs) + 1).encode() + b"\n"
out += b"0000000000 65535 f \n"
for off in offsets:
    out += ("%010d 00000 n \n" % off).encode()
out += b"trailer\n<< /Size " + str(len(objs) + 1).encode() + b" /Root 1 0 R >>\nstartxref\n"
out += str(xref_at).encode() + b"\n%%EOF\n"

target = pathlib.Path("build/web/mavis_pdf_probe.pdf")
target.write_bytes(bytes(out))
print("wrote", target, len(out), "bytes")
