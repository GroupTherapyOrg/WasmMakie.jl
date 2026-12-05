# Bundled fonts (T-001) — Makie's default sans family (renamed/subsetted WOFF2
# per GUST/LPPL 1.3c; see assets/fonts/MANIFEST-wasmmakie-fonts.txt) with
# unmodified DejaVu Sans available opt-in via `full_fonts = true`.
#
# Family indices in the canvas op `set_font(fam, ...)` and the glue's `S.fonts`
# table:
#   0 = "WasmMakie Heros"      (default sans; 4 WOFF2 faces via weight/style)
#   1 = "DejaVu Sans"          (opt-in wide-coverage fallback via full_fonts = true)
#   2 = monospace              (generic CSS monospace)
#   3 = serif                  (Computer Modern / Latin Modern Roman / Georgia)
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
const _FONT_FACES_DATA_CACHE = Ref{Union{Nothing, Vector{Dict{String, Any}}}}(nothing)
const _FONT_FACES_FULL_DATA_CACHE = Ref{Union{Nothing, Vector{Dict{String, Any}}}}(nothing)
const _FONT_FACES_JSON_CACHE = Ref{Union{Nothing, String}}(nothing)
const _FONT_FACES_FULL_JSON_CACHE = Ref{Union{Nothing, String}}(nothing)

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

# Cached singleton array of `{family, weight, style, url}` dicts. Returning the
# same immutable object across calls lets notebook hosts deduplicate the font
# payload by object identity across cells and reactive slider ticks.
function _font_faces_data(; full_fonts::Bool = false)::Vector{Dict{String, Any}}
    ref = full_fonts ? _FONT_FACES_FULL_DATA_CACHE : _FONT_FACES_DATA_CACHE
    cached = ref[]
    cached !== nothing && return cached
    return lock(_FONT_CACHE_LOCK) do
        cached2 = ref[]
        cached2 !== nothing && return cached2
        faces = _build_font_faces_data(full_fonts ? FONT_FACES_ALL : FONT_FACES)
        ref[] = faces
        return faces
    end
end

"""
    font_faces_json(; full_fonts = false, font_urls = nothing) -> String

Return bundled faces as a JSON array of `{family, weight, style, url}` for
`canvas2d_load_fonts`. By default embeds the compact subsetted WOFF2 faces
(`WasmMakie Heros`); pass `full_fonts = true` to include `DejaVuSans.ttf`.
Pass `font_urls` (a base URL prefix string, `Dict` mapping filename to URL,
or custom vector of face descriptors) to reference externally hosted files
instead of inline `data:` URLs.
"""
function font_faces_json(; full_fonts::Bool = false, font_urls = nothing)::String
    if font_urls === nothing
        ref = full_fonts ? _FONT_FACES_FULL_JSON_CACHE : _FONT_FACES_JSON_CACHE
        cached = ref[]
        cached !== nothing && return cached
        return lock(_FONT_CACHE_LOCK) do
            cached2 = ref[]
            cached2 !== nothing && return cached2
            json = _encode_font_faces_json(_font_faces_data(; full_fonts = full_fonts))
            ref[] = json
            return json
        end
    end

    specs = full_fonts ? FONT_FACES_ALL : FONT_FACES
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
