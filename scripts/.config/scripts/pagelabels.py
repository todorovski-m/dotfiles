#!/usr/bin/env python3
"""Label the pages of a PDF so that they match the paper's own page numbers.

The cover pages are labelled i, ii, ... and the following pages 1, 2, ...,
or START, START+1, ... for an article that does not begin on page 1.
Without an output file, the input file is overwritten.

Usage:
    pagelabels INPUT.pdf [OUTPUT.pdf] COVER [--start START]

Arguments:
    INPUT.pdf      PDF to label
    OUTPUT.pdf     optional: write a labelled copy here and keep INPUT unchanged
    COVER          number of pages before the first page of the paper (0 if none)
    --start START  page number printed on the first page of the paper (default 1)

Examples:
    pagelabels paper.pdf 1
    pagelabels paper.pdf 1 --start 1021
    pagelabels paper.pdf ~/path/to/vault/paper.pdf 1

Requires:
    pypdf (python3 -m pip install pypdf)

Installation (use full paths):
    chmod +x /path/to/dotfiles/pagelabels.py
    mkdir -p ~/.local/bin      # this folder has to be on the PATH
    ln -s /path/to/dotfiles/pagelabels.py ~/.local/bin/pagelabels
"""

import argparse
import os
import shutil
import sys

try:
    from pypdf import PdfWriter
    from pypdf.errors import DependencyError, PyPdfError
except ImportError:
    sys.exit(f"pypdf is missing. Install it with:\n    {sys.executable} -m pip install pypdf")


def parse_args():
    parser = argparse.ArgumentParser(
        usage="pagelabels INPUT.pdf [OUTPUT.pdf] COVER [--start START]",
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        add_help=False,
    )
    parser.add_argument("input")
    parser.add_argument("output", nargs="?")
    parser.add_argument("cover", type=int)
    parser.add_argument("--start", type=int, default=1)
    if len(sys.argv) == 1 or {"-h", "--help"} & set(sys.argv[1:]):
        print(__doc__)
        sys.exit(0)
    return parser.parse_intermixed_args()


def label(src, dst, cover, start):
    """Write src with new page labels to dst and return the labels."""
    writer = PdfWriter(clone_from=src)
    last = len(writer.pages) - 1  # pypdf counts pages from 0

    if not 0 <= cover <= last:
        sys.exit(f"COVER must be between 0 and {last}")
    if start < 1:
        sys.exit("START must be at least 1")

    if cover > 0:
        writer.set_page_label(0, cover - 1, style="/r")  # i, ii, ...
    writer.set_page_label(cover, last, style="/D", start=start)

    # Write to a temporary file first, so that a failure cannot damage the original.
    dst = os.path.realpath(dst)  # update the file a symlink points to, not the link
    tmp = dst + ".tmp"
    try:
        writer.write(tmp)
        shutil.copymode(dst if os.path.exists(dst) else src, tmp)
        os.replace(tmp, dst)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)
    return writer.page_labels


def span(labels):
    return labels[0] if len(labels) == 1 else f"{labels[0]}-{labels[-1]}"


def main():
    args = parse_args()
    dst = args.output or args.input
    try:
        labels = label(args.input, dst, args.cover, args.start)
    except (OSError, PyPdfError, DependencyError) as error:
        sys.exit(f"Cannot label {args.input}: {error}")
    parts = [labels[: args.cover], labels[args.cover :]]
    print(f"{dst}: " + ", ".join(span(part) for part in parts if part))


if __name__ == "__main__":
    main()
