# `L"..."` from LaTeXStrings works like WasmMakie's own.
module WasmMakieLaTeXStringsExt

import LaTeXStrings
import WasmMakie

WasmMakie._text_string(l::LaTeXStrings.LaTeXString)::String = WasmMakie._tex_text(l.s)

end
