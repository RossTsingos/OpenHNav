#!/usr/bin/env python3
"""
lzo1x.py -- pure-Python LZO1X decompressor.

Faithful port of the reference lzo1x_decompress / lzo1x_decompress_safe
control flow from minilzo (lzo1x_d.ch). Decompress only; no compressor.

Needed because QNX Neutrino boot images (STARTUP_HDR_FLAGS1_COMPRESS_LZO)
store the image filesystem as LZO1X blocks, and no lzo module ships with
the system Python.
"""

M2_MAX_OFFSET = 0x0800


class LzoError(Exception):
    pass


def decompress(src, maxout=None):
    """Decompress one LZO1X stream. Returns bytearray."""
    ip = 0
    n = len(src)
    out = bytearray()

    def lit(count):
        nonlocal ip
        if ip + count > n:
            raise LzoError("literal run past end of input")
        out.extend(src[ip:ip + count])
        ip += count

    def match(m_pos, count):
        if m_pos < 0:
            raise LzoError("match offset before start of output")
        # Overlapping copies must be byte-at-a-time.
        for _ in range(count):
            out.append(out[m_pos])
            m_pos += 1

    def varlen(t, base):
        """Extended length encoding: zero bytes each add 255."""
        nonlocal ip
        while src[ip] == 0:
            t += 255
            ip += 1
            if ip >= n:
                raise LzoError("truncated length escape")
        t += base + src[ip]
        ip += 1
        return t

    state = "start"
    t = 0

    while True:
        if state == "start":
            if src[ip] > 17:
                t = src[ip] - 17
                ip += 1
                if t < 4:
                    state = "match_next"
                    continue
                lit(t)
                state = "first_literal_run"
                continue
            state = "top"
            continue

        if state == "top":
            if ip >= n:
                break
            t = src[ip]
            ip += 1
            if t >= 16:
                state = "match"
                continue
            if t == 0:
                t = varlen(0, 15)
            lit(t + 3)
            state = "first_literal_run"
            continue

        if state == "first_literal_run":
            t = src[ip]
            ip += 1
            if t >= 16:
                state = "match"
                continue
            m_pos = len(out) - (1 + M2_MAX_OFFSET) - (t >> 2) - (src[ip] << 2)
            ip += 1
            match(m_pos, 3)
            state = "match_done"
            continue

        if state == "match":
            if t >= 64:
                m_pos = len(out) - 1 - ((t >> 2) & 7) - (src[ip] << 3)
                ip += 1
                t = (t >> 5) - 1
                match(m_pos, t + 2)
                state = "match_done"
                continue
            elif t >= 32:
                t &= 31
                if t == 0:
                    t = varlen(0, 31)
                m_pos = len(out) - 1 - ((src[ip] >> 2) + (src[ip + 1] << 6))
                ip += 2
                match(m_pos, t + 2)
                state = "match_done"
                continue
            elif t >= 16:
                m_pos = len(out) - ((t & 8) << 11)
                t &= 7
                if t == 0:
                    t = varlen(0, 7)
                m_pos -= (src[ip] >> 2) + (src[ip + 1] << 6)
                ip += 2
                if m_pos == len(out):
                    break  # end of stream marker
                m_pos -= 0x4000
                match(m_pos, t + 2)
                state = "match_done"
                continue
            else:
                m_pos = len(out) - 1 - (t >> 2) - (src[ip] << 2)
                ip += 1
                match(m_pos, 2)
                state = "match_done"
                continue

        if state == "match_done":
            t = src[ip - 2] & 3
            if t == 0:
                state = "top"
                continue
            state = "match_next"
            continue

        if state == "match_next":
            lit(t)
            t = src[ip]
            ip += 1
            state = "match"
            continue

        raise LzoError("bad state " + state)

    if maxout is not None and len(out) > maxout:
        raise LzoError(f"output {len(out)} exceeds maxout {maxout}")
    return out


def decompress_blocks(data, offset=0, end=None):
    """
    Walk the QNX startup block container: each block is a 2-byte
    big-endian compressed length followed by that many LZO1X bytes.
    A zero length terminates the stream.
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
            raise LzoError(f"truncated block {nblk} at {pos}")
        out.extend(decompress(chunk))
        pos += blen
        nblk += 1
    return bytes(out), nblk, pos - offset


if __name__ == "__main__":
    import sys
    if len(sys.argv) < 3:
        print("usage: lzo1x.py <in> <out> [start_offset]")
        sys.exit(2)
    raw = open(sys.argv[1], "rb").read()
    start = int(sys.argv[3], 0) if len(sys.argv) > 3 else 0
    blob, nb, used = decompress_blocks(raw, start)
    open(sys.argv[2], "wb").write(blob)
    print(f"blocks={nb} consumed={used} output={len(blob)}")
