import ctypes
import zlib


class Picture(ctypes.Structure):
    _fields_ = [
        ("x", ctypes.c_short), ("y", ctypes.c_short), ("width", ctypes.c_ushort), ("height", ctypes.c_ushort),
        ("xhot", ctypes.c_ushort), ("yhot", ctypes.c_ushort), ("serial", ctypes.c_ulong),
        ("pixels", ctypes.POINTER(ctypes.c_ulong)), ("atom", ctypes.c_ulong), ("name", ctypes.c_char_p),
    ]


x11, fixes = ctypes.CDLL("libX11.so.6"), ctypes.CDLL("libXfixes.so.3")
x11.XOpenDisplay.restype = ctypes.c_void_p
fixes.XFixesGetCursorImage.argtypes = [ctypes.c_void_p]
fixes.XFixesGetCursorImage.restype = ctypes.POINTER(Picture)
picture = fixes.XFixesGetCursorImage(x11.XOpenDisplay(None)).contents
pixels = bytes(picture.pixels[at] & 255 for at in range(picture.width * picture.height))
print(f"{picture.width}x{picture.height}+{picture.xhot}+{picture.yhot}-{zlib.crc32(pixels):x}")
