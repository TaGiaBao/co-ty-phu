## MessagePack tối giản (big-endian chuẩn) cho payload message của Colyseus.
class_name MsgPack
extends RefCounted


static func encode(value: Variant) -> PackedByteArray:
	var out := PackedByteArray()
	_enc(value, out)
	return out


static func _put_be(out: PackedByteArray, v: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		out.append((v >> (i * 8)) & 0xff)


static func _enc(v: Variant, out: PackedByteArray) -> void:
	match typeof(v):
		TYPE_NIL:
			out.append(0xc0)
		TYPE_BOOL:
			out.append(0xc3 if v else 0xc2)
		TYPE_INT:
			var i: int = v
			if i >= 0:
				if i < 128: out.append(i)
				elif i < 256: out.append(0xcc); out.append(i)
				elif i < 65536: out.append(0xcd); _put_be(out, i, 2)
				elif i < 4294967296: out.append(0xce); _put_be(out, i, 4)
				else: out.append(0xcf); _put_be(out, i, 8)
			else:
				if i >= -32: out.append(i & 0xff)
				elif i >= -128: out.append(0xd0); out.append(i & 0xff)
				elif i >= -32768: out.append(0xd1); _put_be(out, i & 0xffff, 2)
				elif i >= -2147483648: out.append(0xd2); _put_be(out, i & 0xffffffff, 4)
				else: out.append(0xd3); _put_be(out, i, 8)
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 9.0e15:
				_enc(int(f), out)
			else:
				out.append(0xcb)
				var b := PackedByteArray()
				b.resize(8)
				b.encode_double(0, f)
				b.reverse()
				out.append_array(b)
		TYPE_STRING, TYPE_STRING_NAME:
			_enc_str(str(v), out)
		TYPE_PACKED_BYTE_ARRAY:
			var pb: PackedByteArray = v
			if pb.size() < 256: out.append(0xc4); out.append(pb.size())
			else: out.append(0xc6); _put_be(out, pb.size(), 4)
			out.append_array(pb)
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			var arr: Array = Array(v)
			var n := arr.size()
			if n < 16: out.append(0x90 | n)
			elif n < 65536: out.append(0xdc); _put_be(out, n, 2)
			else: out.append(0xdd); _put_be(out, n, 4)
			for e in arr: _enc(e, out)
		TYPE_DICTIONARY:
			var d: Dictionary = v
			var n := d.size()
			if n < 16: out.append(0x80 | n)
			elif n < 65536: out.append(0xde); _put_be(out, n, 2)
			else: out.append(0xdf); _put_be(out, n, 4)
			for k in d:
				_enc(str(k), out)
				_enc(d[k], out)
		_:
			_enc_str(str(v), out)


static func _enc_str(s: String, out: PackedByteArray) -> void:
	var b := s.to_utf8_buffer()
	var n := b.size()
	if n < 32: out.append(0xa0 | n)
	elif n < 256: out.append(0xd9); out.append(n)
	elif n < 65536: out.append(0xda); _put_be(out, n, 2)
	else: out.append(0xdb); _put_be(out, n, 4)
	out.append_array(b)


## Giải mã một giá trị bắt đầu tại offset. Trả về [giá trị, offset mới].
static func decode(b: PackedByteArray, offset: int = 0) -> Array:
	var r := _Reader.new(b, offset)
	var v = r.read()
	return [v, r.pos]


class _Reader:
	var b: PackedByteArray
	var pos: int

	func _init(bytes: PackedByteArray, p: int) -> void:
		b = bytes
		pos = p

	func u(n: int) -> int:
		var v := 0
		for i in n:
			v = (v << 8) | b[pos + i]
		pos += n
		return v

	func s(n: int) -> int:
		var v := u(n)
		var bits := n * 8
		if bits < 64 and v >= (1 << (bits - 1)):
			v -= (1 << bits)
		return v

	func str_n(n: int) -> String:
		var t := b.slice(pos, pos + n).get_string_from_utf8()
		pos += n
		return t

	func arr_n(n: int) -> Array:
		var a: Array = []
		for i in n: a.append(read())
		return a

	func map_n(n: int) -> Dictionary:
		var d := {}
		for i in n:
			var k = read()
			d[k] = read()
		return d

	func float_be(n: int) -> float:
		var tmp := b.slice(pos, pos + n)
		tmp.reverse()
		pos += n
		return tmp.decode_float(0) if n == 4 else tmp.decode_double(0)

	func read() -> Variant:
		var c: int = b[pos]
		pos += 1
		if c <= 0x7f: return c
		if c >= 0xe0: return c - 256
		if c & 0xf0 == 0x80: return map_n(c & 0x0f)
		if c & 0xf0 == 0x90: return arr_n(c & 0x0f)
		if c & 0xe0 == 0xa0: return str_n(c & 0x1f)
		match c:
			0xc0: return null
			0xc2: return false
			0xc3: return true
			0xc4: var n := u(1); var x := b.slice(pos, pos + n); pos += n; return x
			0xc5: var n := u(2); var x := b.slice(pos, pos + n); pos += n; return x
			0xc6: var n := u(4); var x := b.slice(pos, pos + n); pos += n; return x
			0xca: return float_be(4)
			0xcb: return float_be(8)
			0xcc: return u(1)
			0xcd: return u(2)
			0xce: return u(4)
			0xcf: return u(8)
			0xd0: return s(1)
			0xd1: return s(2)
			0xd2: return s(4)
			0xd3: return u(8)
			0xd9: return str_n(u(1))
			0xda: return str_n(u(2))
			0xdb: return str_n(u(4))
			0xdc: return arr_n(u(2))
			0xdd: return arr_n(u(4))
			0xde: return map_n(u(2))
			0xdf: return map_n(u(4))
			0xd4: pos += 2; return null  # fixext (không dùng)
			0xd5: pos += 3; return null
			0xd6: pos += 5; return null
			0xd7: pos += 9; return null
			0xd8: pos += 17; return null
		push_warning("MsgPack: mã không hỗ trợ 0x%x" % c)
		return null
