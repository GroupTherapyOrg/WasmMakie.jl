# Bundled fonts (T-001) — Makie's default sans family (renamed/subsetted WOFF2
# per GUST/LPPL 1.3c; see assets/fonts/MANIFEST-wasmmakie-fonts.txt) with
# unmodified DejaVu Sans available opt-in via `full_fonts = true`.
#
# Family indices in the canvas op `set_font(fam, ...)` and the glue's `S.fonts`
# table:
#   0 = "WasmMakie Heros"      (default sans; 4 WOFF2 faces via weight/style)
#   1 = "DejaVu Sans"          (opt-in wide-coverage fallback via full_fonts = true)
#   2 = monospace              (generic CSS monospace)
#   3 = "WasmMakie Modern"     (the LaTeX font; sent only with figures that use it)
#
# `canvas2d_load_fonts(faces)` in the glue (ops.jl) registers these via
# FontFace so `fill_text`/`measure_text` use IDENTICAL fonts in every host —
# hosts pass `font_faces_json()` output (self-contained data: URLs) or their
# own hosted URLs (`font_urls`) in the same shape.

const FONTS_DIR = joinpath(dirname(@__DIR__), "assets", "fonts")

"(family, weight, style, filename) for default bundled WOFF2 faces."
const FONT_FACES = [
    ("WasmMakie Heros", 400, "normal", "WasmMakieHeros-Regular.woff2"),
    ("WasmMakie Heros", 700, "normal", "WasmMakieHeros-Bold.woff2"),
    ("WasmMakie Heros", 400, "italic", "WasmMakieHeros-Italic.woff2"),
    ("WasmMakie Heros", 700, "italic", "WasmMakieHeros-BoldItalic.woff2"),
]

"(family, weight, style, filename) for additional opt-in full-coverage faces."
const FONT_FACES_EXTRA = [
    ("DejaVu Sans", 400, "normal", "DejaVuSans.ttf"),
]

"(family, weight, style, filename) of the LaTeX font, for figures that use it."
const FONT_FACES_SERIF = [
    ("WasmMakie Modern", 400, "normal", "WasmMakieModern-Regular.woff2"),
    ("WasmMakie Modern", 700, "normal", "WasmMakieModern-Bold.woff2"),
    ("WasmMakie Modern", 400, "italic", "WasmMakieModern-Italic.woff2"),
    ("WasmMakie Modern", 700, "italic", "WasmMakieModern-BoldItalic.woff2"),
]

"(family, weight, style, filename) for all bundled faces including opt-in fallback."
const FONT_FACES_ALL = vcat(FONT_FACES, FONT_FACES_EXTRA)

function _font_mime(file::AbstractString)
    endswith(file, ".woff2") && return "font/woff2"
    endswith(file, ".otf") && return "font/otf"
    return "font/ttf"
end

# Local base64 (RFC 4648) so WasmMakie stays dependency-free — adding the
# Base64 stdlib to [deps] changes the precompile image and re-triggers the
# known Julia 1.12 GC segfault at the C-002 subprocess-oracle testset.
const _B64 = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function _base64encode(bytes::Vector{UInt8})
    n = length(bytes)
    out = Vector{UInt8}(undef, 4 * cld(n, 3))
    o = 1
    i = 1
    while i + 2 <= n
        v = (UInt32(bytes[i]) << 16) | (UInt32(bytes[i + 1]) << 8) | UInt32(bytes[i + 2])
        out[o] = _B64[((v >> 18) & 0x3f) + 1]
        out[o + 1] = _B64[((v >> 12) & 0x3f) + 1]
        out[o + 2] = _B64[((v >> 6) & 0x3f) + 1]
        out[o + 3] = _B64[(v & 0x3f) + 1]
        o += 4
        i += 3
    end
    rem = n - i + 1
    if rem == 1
        v = UInt32(bytes[i]) << 16
        out[o] = _B64[((v >> 18) & 0x3f) + 1]
        out[o + 1] = _B64[((v >> 12) & 0x3f) + 1]
        out[o + 2] = UInt8('=')
        out[o + 3] = UInt8('=')
    elseif rem == 2
        v = (UInt32(bytes[i]) << 16) | (UInt32(bytes[i + 1]) << 8)
        out[o] = _B64[((v >> 18) & 0x3f) + 1]
        out[o + 1] = _B64[((v >> 12) & 0x3f) + 1]
        out[o + 2] = _B64[((v >> 6) & 0x3f) + 1]
        out[o + 3] = UInt8('=')
    end
    return String(out)
end

function _escape_json_str(s::AbstractString)::String
    buf = IOBuffer()
    for c in String(s)
        if c == '"'
            write(buf, "\\\"")
        elseif c == '\\'
            write(buf, "\\\\")
        elseif c == '\n'
            write(buf, "\\n")
        elseif c == '\r'
            write(buf, "\\r")
        elseif c == '\t'
            write(buf, "\\t")
        else
            write(buf, c)
        end
    end
    return String(take!(buf))
end

function _encode_font_faces_json(faces::Vector{Dict{String, Any}})::String
    entries = String[]
    for face in faces
        push!(
            entries,
            "{\"family\":\"$(_escape_json_str(face["family"]))\"," *
                "\"weight\":$(face["weight"])," *
                "\"style\":\"$(_escape_json_str(face["style"]))\"," *
                "\"url\":\"$(_escape_json_str(face["url"]))\"}",
        )
    end
    return "[" * join(entries, ",") * "]"
end

const _FONT_CACHE_LOCK = ReentrantLock()
# What to send: the default faces, DejaVu Sans, and which of the four LaTeX faces.
const _FontChoice = Tuple{Bool, Bool, NTuple{4, Bool}}
const _FONT_DATA_CACHE = Dict{_FontChoice, Vector{Dict{String, Any}}}()
const _FONT_JSON_CACHE = Dict{_FontChoice, String}()

_serif_choice(serif::Bool)::NTuple{4, Bool} = (serif, serif, serif, serif)
_serif_choice(serif::NTuple{4, Bool})::NTuple{4, Bool} = serif
function _font_specs((default, full, serif)::_FontChoice)
    out = eltype(FONT_FACES)[]
    default && append!(out, FONT_FACES)
    default && full && append!(out, FONT_FACES_EXTRA)
    return append!(out, FONT_FACES_SERIF[collect(serif)])
end

"Which faces of the LaTeX font a drawing uses."
function _serif_faces(commands)::NTuple{4, Bool}
    used = [false, false, false, false]
    for c in commands
        c.op === :set_font && c.iargs[1] == 3 && (used[1 + (c.iargs[2] >= 700) + 2 * (c.iargs[3] != 0)] = true)
    end
    return (used[1], used[2], used[3], used[4])
end

function _build_font_faces_data(face_specs)::Vector{Dict{String, Any}}
    faces = Dict{String, Any}[]
    for (family, weight, style, file) in face_specs
        bytes = read(joinpath(FONTS_DIR, file))
        b64 = _base64encode(bytes)
        url = "data:$(_font_mime(file));base64,$(b64)"
        push!(
            faces,
            Dict{String, Any}(
                "family" => family,
                "weight" => weight,
                "style" => style,
                "url" => url,
            ),
        )
    end
    return faces
end

# The same array is returned for the same choice, so notebook hosts can send the
# fonts once and reuse them across cells and slider moves.
function _font_faces_data(; full_fonts::Bool = false, serif = false, default::Bool = true)::Vector{Dict{String, Any}}
    choice = (default, full_fonts, _serif_choice(serif))
    return lock(_FONT_CACHE_LOCK) do
        get!(() -> _build_font_faces_data(_font_specs(choice)), _FONT_DATA_CACHE, choice)
    end
end

"""
    font_faces_json(; full_fonts = false, serif = false, font_urls = nothing) -> String

Return bundled faces as a JSON array of `{family, weight, style, url}` for
`canvas2d_load_fonts`. By default embeds the compact subsetted WOFF2 faces
(`WasmMakie Heros`); pass `full_fonts = true` to include `DejaVuSans.ttf`, and
`serif = true` for the font of `theme_latexfonts()`.
Pass `font_urls` (a base URL prefix string, `Dict` mapping filename to URL,
or custom vector of face descriptors) to reference externally hosted files
instead of inline `data:` URLs.
"""
function font_faces_json(; full_fonts::Bool = false, serif = false, font_urls = nothing, default::Bool = true)::String
    choice = (default, full_fonts, _serif_choice(serif))
    if font_urls === nothing
        return lock(_FONT_CACHE_LOCK) do
            get!(_FONT_JSON_CACHE, choice) do
                _encode_font_faces_json(_font_faces_data(; full_fonts = full_fonts, serif = serif, default = default))
            end
        end
    end

    specs = _font_specs(choice)
    faces = Dict{String, Any}[]
    if font_urls isa AbstractString
        base = rstrip(String(font_urls), '/')
        for (family, weight, style, file) in specs
            url = isempty(base) ? file : "$(base)/$(file)"
            push!(
                faces,
                Dict{String, Any}(
                    "family" => family,
                    "weight" => weight,
                    "style" => style,
                    "url" => url,
                ),
            )
        end
    elseif font_urls isa AbstractDict
        for (family, weight, style, file) in specs
            url = if haskey(font_urls, file)
                String(font_urls[file])
            elseif haskey(font_urls, Symbol(file))
                String(font_urls[Symbol(file)])
            elseif family == "WasmMakie Modern"
                continue # the browser's own serif font
            else
                error("WasmMakie.font_faces_json: missing URL in font_urls for $(file)")
            end
            push!(
                faces,
                Dict{String, Any}(
                    "family" => family,
                    "weight" => weight,
                    "style" => style,
                    "url" => url,
                ),
            )
        end
    elseif font_urls isa AbstractVector
        for item in font_urls
            push!(
                faces,
                Dict{String, Any}(
                    "family" => String(item isa AbstractDict ? item["family"] : item.family),
                    "weight" => Int(item isa AbstractDict ? item["weight"] : item.weight),
                    "style" => String(item isa AbstractDict ? item["style"] : item.style),
                    "url" => String(item isa AbstractDict ? item["url"] : item.url),
                ),
            )
        end
    else
        error("WasmMakie.font_faces_json: unsupported font_urls type $(typeof(font_urls))")
    end
    return _encode_font_faces_json(faces)
end

"""
    live_js_glue(; serif = false) -> String

`js_glue()` for pages whose figures are drawn by a running module. It also loads the regular
and the bold face as soon as the page starts. The slanted faces are left to the browser, which
slants the regular one: for this font that looks the same, and the page stays small.
Pages that draw with `theme_latexfonts()` need `serif = true`, which adds about 110 KB.
"""
function live_js_glue(; serif::Bool = false)::String
    faces = serif ? vcat(FONT_FACES[1:2], FONT_FACES_SERIF[1:3]) : FONT_FACES[1:2]
    return js_glue() * "canvas2d_load_fonts(" * _encode_font_faces_json(_build_font_faces_data(faces)) * ");\n"
end
