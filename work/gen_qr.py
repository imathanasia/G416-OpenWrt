#!/usr/bin/env python3
"""Generate a QR code PNG from a given URL using segno.

Usage: python3 gen_qr.py <url> --out <output_path>
"""
import sys
import argparse
import segno

def main():
    parser = argparse.ArgumentParser(description="Create QR code PNG from URL")
    parser.add_argument("url", help="The URL to encode")
    parser.add_argument("--out", default="/tmp/qr.png", help="Output PNG path (default /tmp/qr.png)")
    args = parser.parse_args()

    qr = segno.make(args.url)
    qr.save(args.out, scale=5)
    print(f"QR PNG written to: {args.out}")

if __name__ == "__main__":
    main()
