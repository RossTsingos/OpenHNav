#!/usr/bin/env python3
"""
ucl_nrv2b.py -- pure-Python UCL NRV2B decompressor.

Port of ucl_nrv2b_decompress_8 / _le32 from the UCL reference implementation
(n2b_d.c). Decompress only.

Needed because QNX Neutrino boot images built with
STARTUP_HDR_FLAGS1_COMPRESS_UCL (flags1 & 0x1c == 0x0c) store the image
filesystem as NRV2B streams. MMI 3G uses this for the *emergency* image
(ifs-emg.ifs) while the application image (ifs-root.ifs) uses LZO1X --
see tools/lzo1x.py.

Bit reader, 8-bit variant (UCL GETBIT_8):

    bb = (bb & 0x7f) ? bb*2 : (src[ilen++]*2 + 1)
    bit = (bb >> 8) & 1

The low-7-bit test acts as a sentinel: a byte is loaded as (b<<1)|1, so after
eight shifts the low seven bits are zero and the next byte is pulled in. Bits
are consumed MSB-first.
"""

import sys

M2_MAX_OFFSET = 0xD00


class UclError(Exception):
    pass


def _decompress(src, variant="8"):
    """Decompress one NRV2B stream. variant is '8' or 'le32'."""
    n = len(src)
    dst = bytearray()
    ilen = 0
    bb = 0
    bc = 0
    last_m_off = 1

    if variant == "8":
        def getbit():
            nonlocal bb, ilen
            if bb & 0x7F:
                bb = (bb * 2) & 0xFFFFFFFF
            else:
                if ilen >= n:
                    raise UclError("input overrun in bit reader")
                bb = src[ilen] * 2 + 1
                ilen += 1
            return (bb >> 8) & 1
    else:
        def getbit():
            nonlocal bb, bc, ilen
            if bc > 0:
                bc -= 1
                return (bb >> bc) & 1
            if ilen + 4 > n:
                raise UclError("input overrun in bit reader")
            bb = int.from_bytes(src[ilen:ilen + 4], "little")
            ilen += 4
            bc = 31
            return (bb >> 31) & 1

    while True:
        # Literal run: a 1 bit means "emit one literal byte".
        while getbit():
            if ilen >= n:
                raise UclError("input overrun reading literal")
            dst.append(src[ilen])
            ilen += 1

        # Match offset, high part: bit-gamma code. Each round reads one value
        # bit then one continuation bit.
        m_off = 1
        while True:
            m_off = m_off * 2 + getbit()
            if m_off > 0xFFFFFF + 3:
                raise UclError("lookbehind overrun (m_off too large)")
            if getbit():
                break

        if m_off == 2:
            # m_off high part of 2 means "reuse the previous offset", and no
            # low byte is read.
            m_off = last_m_off
        else:
            if ilen >= n:
                raise UclError("input overrun reading offset low byte")
            m_off = (m_off - 3) * 256 + src[ilen]
            ilen += 1
            if m_off == 0xFFFFFFFF:
                break  # end of stream
            m_off += 1
            last_m_off = m_off

        # Match length: unconditional 2-bit prefix; 0 escapes to a gamma code.
        m_len = getbit()
        m_len = m_len * 2 + getbit()
        if m_len == 0:
            m_len = 1
            while True:
                m_len = m_len * 2 + getbit()
                if m_len > len(dst) + (1 << 24):
                    raise UclError("output overrun computing m_len")
                if getbit():
                    break
            m_len += 2

        if m_off > M2_MAX_OFFSET:
            m_len += 1

        if m_off > len(dst):
            raise UclError(f"lookbehind overrun: m_off={m_off} olen={len(dst)}")

        # Copies m_len + 1 bytes; may overlap, so go byte at a time.
        pos = len(dst) - m_off
        for _ in range(m_len + 1):
            dst.append(dst[pos])
            pos += 1

    return dst, ilen


def decompress(src, variant=None, strict=True):
    """
    Decompress one NRV2B stream, auto-detecting the bit-reader variant if not
    given. With strict=True, require the whole input to be consumed -- the
    reference implementation returns UCL_E_INPUT_NOT_CONSUMED otherwise, and
    for a block container a short read means a desynchronised decoder.
    """
    variants = (variant,) if variant else ("8", "le32")
    last = None
    for v in variants:
        try:
            out, ilen = _decompress(src, v)
        except UclError as exc:
            last = exc
            continue
        if strict and ilen != len(src):
            last = UclError(f"input not consumed: used {ilen} of {len(src)}")
            continue
        return bytes(out)
    raise UclError(f"no NRV2B variant decoded this stream: {last}")


def decompress_blocks(data, offset=0, end=None, variant="8"):
    """
    Walk the QNX startup block container: 2-byte big-endian compressed length
    followed by that many NRV2B bytes; a zero length terminates.
    Returns (output_bytes, nblocks, bytes_consumed).
    """
    if end is None:
        end = len(data)
    out = bytearray()
    pos = offset
    nblk = 0
    while pos + 2 <= end:
        blen = (data[pos] << 8) | data[pos + 1]
        pos += 2
        if blen == 0:
            break
        chunk = data[pos:pos + blen]
        if len(chunk) < blen:
            raise UclError(f"truncated block {nblk} at {pos}")
        out.extend(decompress(chunk, variant))
        pos += blen
        nblk += 1
    return bytes(out), nblk, pos - offset


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("usage: ucl_nrv2b.py <in> <out> [start_offset] [variant]")
        sys.exit(2)
    raw = open(sys.argv[1], "rb").read()
    start = int(sys.argv[3], 0) if len(sys.argv) > 3 else 0
    var = sys.argv[4] if len(sys.argv) > 4 else "8"
    blob, nb, used = decompress_blocks(raw, start, variant=var)
    open(sys.argv[2], "wb").write(blob)
    print(f"blocks={nb} consumed={used} output={len(blob)}")
