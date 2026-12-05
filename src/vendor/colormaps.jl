# VENDORED (sampled RGB LUTs) from ColorSchemes.jl / Makie colormaps. License: MIT.
# Compact UInt32 0xRRGGBB stop tables keep wasm bundle overhead ~3 KB across all 25 colormaps.

const CMAP_VIRIDIS = Int64(0)
const CMAP_PLASMA = Int64(1)
const CMAP_INFERNO = Int64(2)
const CMAP_MAGMA = Int64(3)
const CMAP_CIVIDIS = Int64(4)
const CMAP_TURBO = Int64(5)
const CMAP_THERMAL = Int64(6)
const CMAP_HALINE = Int64(7)
const CMAP_DEEP = Int64(8)
const CMAP_DENSE = Int64(9)
const CMAP_RDBU = Int64(10)
const CMAP_COOLWARM = Int64(11)
const CMAP_BALANCE = Int64(12)
const CMAP_GRAYS = Int64(13)
const CMAP_SPECTRAL = Int64(14)
const CMAP_TAB10 = Int64(15)
const CMAP_SET1 = Int64(16)
const CMAP_DARK2 = Int64(17)
const CMAP_HOT = Int64(18)
const CMAP_JET = Int64(19)
const CMAP_BLUES = Int64(20)
const CMAP_REDS = Int64(21)
const CMAP_GREENS = Int64(22)
const CMAP_ROMA = Int64(23)
const CMAP_VIK = Int64(24)
const CMAP_ORANGES = Int64(25)
const CMAP_PURPLES = Int64(26)
const CMAP_YLORRD = Int64(27)
const CMAP_YLGNBU = Int64(28)
const CMAP_SEISMIC = Int64(29)
const CMAP_BWR = Int64(30)
const CMAP_PIYG = Int64(31)
const CMAP_PRGN = Int64(32)
const CMAP_TWILIGHT = Int64(33)

const _LUT_PLASMA = UInt32[
    0x000d0887,
    0x00220690,
    0x00310596,
    0x003f049c,
    0x004c02a1,
    0x005901a5,
    0x006600a7,
    0x007201a8,
    0x007e03a8,
    0x008909a6,
    0x009511a2,
    0x009f1a9c,
    0x00a92396,
    0x00b22c8e,
    0x00bb3587,
    0x00c33e80,
    0x00cb4778,
    0x00d25071,
    0x00d9596a,
    0x00e06263,
    0x00e66c5c,
    0x00eb7555,
    0x00f07f4f,
    0x00f48a48,
    0x00f89441,
    0x00fb9f3a,
    0x00fdab33,
    0x00feb72d,
    0x00fdc328,
    0x00fcd025,
    0x00f9dd25,
    0x00f5eb27,
    0x00f0f921,
]
const _LUT_INFERNO = UInt32[
    0x00000004,
    0x00040312,
    0x000b0724,
    0x00150b37,
    0x00210c4a,
    0x002e0a5a,
    0x003c0965,
    0x004a0c6b,
    0x0057106d,
    0x0063146e,
    0x0070196e,
    0x007d1e6d,
    0x0089226a,
    0x00962766,
    0x00a32b61,
    0x00af315c,
    0x00bb3755,
    0x00c63e4d,
    0x00d14644,
    0x00db4f3b,
    0x00e35932,
    0x00eb6528,
    0x00f1711e,
    0x00f67f14,
    0x00f98d0a,
    0x00fb9c06,
    0x00fcab0f,
    0x00fbba1f,
    0x00f9ca32,
    0x00f5d949,
    0x00f2e865,
    0x00f3f586,
    0x00fcffa4,
]
const _LUT_MAGMA = UInt32[
    0x00000004,
    0x00030311,
    0x000a0822,
    0x00130d33,
    0x001d1146,
    0x0028115a,
    0x0036106a,
    0x00430f76,
    0x0050127c,
    0x005d177f,
    0x00691c81,
    0x00762181,
    0x00822681,
    0x008f2a81,
    0x009c2e7f,
    0x00a9327d,
    0x00b63779,
    0x00c33b75,
    0x00cf4170,
    0x00db486a,
    0x00e65163,
    0x00ee5c5e,
    0x00f5695c,
    0x00f9785d,
    0x00fb8761,
    0x00fd9668,
    0x00fea571,
    0x00feb47b,
    0x00fec387,
    0x00fed194,
    0x00fde0a2,
    0x00fceeb0,
    0x00fcfdbf,
]
const _LUT_CIVIDIS = UInt32[
    0x0000204d,
    0x0000265a,
    0x00002c68,
    0x0000306f,
    0x0005366e,
    0x001e3c6d,
    0x002c426c,
    0x0037476b,
    0x00414d6b,
    0x004a536b,
    0x0052596c,
    0x00595e6d,
    0x0061646f,
    0x00686a71,
    0x006f7073,
    0x00757676,
    0x007c7b78,
    0x00848279,
    0x008c8879,
    0x00948e78,
    0x009c9477,
    0x00a49b76,
    0x00aca174,
    0x00b4a872,
    0x00bdaf6f,
    0x00c5b66c,
    0x00cebd68,
    0x00d7c463,
    0x00e0cb5e,
    0x00e9d358,
    0x00f2da50,
    0x00fbe248,
    0x00ffea46,
]
const _LUT_TURBO = UInt32[
    0x0030123b,
    0x00392a73,
    0x004040a1,
    0x004456c7,
    0x00466be3,
    0x00467ff6,
    0x004293ff,
    0x0037a7fa,
    0x0029bbec,
    0x001dcdd8,
    0x0018dcc3,
    0x001ee8b0,
    0x0031f299,
    0x004cf97e,
    0x006bfd64,
    0x008aff4d,
    0x00a3fd3c,
    0x00b8f735,
    0x00cced34,
    0x00dee037,
    0x00edd03a,
    0x00f8c03a,
    0x00fdae35,
    0x00fe982c,
    0x00fb8022,
    0x00f56817,
    0x00ec520f,
    0x00e04009,
    0x00d23105,
    0x00c02302,
    0x00ac1701,
    0x00950d01,
    0x007a0403,
]
const _LUT_THERMAL = UInt32[
    0x00042333,
    0x00052943,
    0x00082e54,
    0x000e3167,
    0x0018337c,
    0x00273491,
    0x0039339e,
    0x0049369f,
    0x00563b9c,
    0x00614098,
    0x006c4695,
    0x00774b91,
    0x00824f8f,
    0x008d548c,
    0x0098588a,
    0x00a45b86,
    0x00b05f82,
    0x00bc637d,
    0x00c86676,
    0x00d36b6e,
    0x00de7065,
    0x00e8765b,
    0x00f07e51,
    0x00f58748,
    0x00f99242,
    0x00fb9e3e,
    0x00fcab3c,
    0x00fbb83d,
    0x00f9c541,
    0x00f7d246,
    0x00f3df4c,
    0x00eeed53,
    0x00e8fa5b,
]
const _LUT_HALINE = UInt32[
    0x002a186c,
    0x002d1a7f,
    0x002e1d93,
    0x002a25a1,
    0x002033a2,
    0x0016409d,
    0x000f4a98,
    0x000c5394,
    0x000f5b90,
    0x0015628e,
    0x001c698c,
    0x0022708a,
    0x00287789,
    0x002e7e89,
    0x00338588,
    0x00378c88,
    0x003c9387,
    0x00409a86,
    0x0044a184,
    0x0049a882,
    0x004fb07e,
    0x0057b77a,
    0x0060be74,
    0x006bc56e,
    0x0079cb67,
    0x0089d061,
    0x009cd55c,
    0x00afd95d,
    0x00c2dd64,
    0x00d2e16f,
    0x00e2e57c,
    0x00f0ea8b,
    0x00fdef9a,
]
const _LUT_DEEP = UInt32[
    0x00fdfecc,
    0x00edf7c3,
    0x00ddf2ba,
    0x00ccecb3,
    0x00bbe6ac,
    0x00aae0a8,
    0x0099dba5,
    0x0088d4a3,
    0x0078cea3,
    0x006cc7a3,
    0x0062bfa4,
    0x005bb7a4,
    0x0055afa3,
    0x0051a7a3,
    0x004e9ea1,
    0x004b96a0,
    0x00488e9e,
    0x0046869c,
    0x00437f9a,
    0x00417799,
    0x003f6f97,
    0x003e6795,
    0x003e5e93,
    0x003e5691,
    0x00404d8c,
    0x00414582,
    0x00413e76,
    0x003f3869,
    0x003b325c,
    0x00372c4f,
    0x00322643,
    0x002d2037,
    0x00281a2c,
]
const _LUT_DENSE = UInt32[
    0x00e6f1f1,
    0x00d8eaec,
    0x00cbe4e8,
    0x00bedde5,
    0x00b1d6e3,
    0x00a5cfe2,
    0x009ac8e2,
    0x008fc1e2,
    0x0086b9e3,
    0x007fb2e4,
    0x0079a9e4,
    0x0075a1e5,
    0x007498e4,
    0x00738ee3,
    0x007485e0,
    0x00767bdb,
    0x007772d5,
    0x007968ce,
    0x00795fc6,
    0x007956bd,
    0x00784eb3,
    0x007745a8,
    0x00753d9d,
    0x00723591,
    0x006f2e85,
    0x006b2778,
    0x0066216b,
    0x00601c5e,
    0x00591851,
    0x00521544,
    0x00491238,
    0x0040102e,
    0x00360e24,
]
const _LUT_RDBU = UInt32[
    0x0067001f,
    0x00b2182b,
    0x00d6604d,
    0x00f4a582,
    0x00fddbc7,
    0x00f7f7f7,
    0x00d1e5f0,
    0x0092c5de,
    0x004393c3,
    0x002166ac,
    0x00053061,
]
const _LUT_COOLWARM = UInt32[
    0x003b4cc0,
    0x00445acc,
    0x004e68d7,
    0x005775e1,
    0x006282ea,
    0x006c8ef1,
    0x00779af7,
    0x0082a5fb,
    0x008db0fe,
    0x0098b9ff,
    0x00a3c2fe,
    0x00aec9fd,
    0x00b8d0f9,
    0x00c2d5f4,
    0x00ccd9ed,
    0x00d4dbe6,
    0x00dddcdc,
    0x00e5d8d1,
    0x00ecd3c5,
    0x00f1ccb9,
    0x00f4c4ad,
    0x00f7bba0,
    0x00f7b194,
    0x00f6a687,
    0x00f49a7b,
    0x00f18d6f,
    0x00ec7f63,
    0x00e57058,
    0x00de604d,
    0x00d55042,
    0x00cb3d38,
    0x00c0282f,
    0x00b40426,
]
const _LUT_BALANCE = UInt32[
    0x00181c43,
    0x0020275b,
    0x00263276,
    0x00293c93,
    0x002548af,
    0x001059be,
    0x000e6abd,
    0x002379bb,
    0x003887ba,
    0x004d95ba,
    0x0064a2bc,
    0x007dadbf,
    0x0096b9c5,
    0x00afc5cd,
    0x00c6d1d6,
    0x00dddfe1,
    0x00f1ecec,
    0x00e9dbd7,
    0x00e3c8c0,
    0x00ddb5a9,
    0x00d7a392,
    0x00d2917b,
    0x00cc7f65,
    0x00c66c4f,
    0x00c0593c,
    0x00b9452c,
    0x00af3024,
    0x00a11d25,
    0x008f1029,
    0x007b0e29,
    0x00650f24,
    0x00500d1c,
    0x003c0912,
]
const _LUT_GRAYS = UInt32[
    0x00000000,
    0x00090909,
    0x00191919,
    0x00292828,
    0x00373736,
    0x00454545,
    0x00545353,
    0x00626261,
    0x00717170,
    0x0080807f,
    0x0090908f,
    0x00a0a09f,
    0x00b1b1b0,
    0x00c3c3c2,
    0x00d6d6d5,
    0x00eaeae8,
    0x00fffffd,
]
const _LUT_SPECTRAL = UInt32[
    0x009e0142,
    0x00d53e4f,
    0x00f46d43,
    0x00fdae61,
    0x00fee08b,
    0x00ffffbf,
    0x00e6f598,
    0x00abdda4,
    0x0066c2a5,
    0x003288bd,
    0x005e4fa2,
]
const _LUT_TAB10 = UInt32[
    0x001f77b4,
    0x00ff7f0e,
    0x002ca02c,
    0x00d62728,
    0x009467bd,
    0x008c564b,
    0x00e377c2,
    0x007f7f7f,
    0x00bcbd22,
    0x0017becf,
]
const _LUT_SET1 = UInt32[
    0x00e41a1c,
    0x00377eb8,
    0x004daf4a,
    0x00984ea3,
    0x00ff7f00,
    0x00ffff33,
    0x00a65628,
    0x00f781bf,
    0x00999999,
]
const _LUT_DARK2 = UInt32[
    0x001b9e77,
    0x00d95f02,
    0x007570b3,
    0x00e7298a,
    0x0066a61e,
    0x00e6ab02,
    0x00a6761d,
    0x00666666,
]
const _LUT_HOT = UInt32[
    0x000b0000,
    0x00200000,
    0x00340000,
    0x00490000,
    0x005e0000,
    0x00730000,
    0x00880000,
    0x009d0000,
    0x00b20000,
    0x00c70000,
    0x00dc0000,
    0x00f10000,
    0x00ff0700,
    0x00ff1c00,
    0x00ff3000,
    0x00ff4500,
    0x00ff5a00,
    0x00ff6f00,
    0x00ff8400,
    0x00ff9900,
    0x00ffae00,
    0x00ffc300,
    0x00ffd800,
    0x00ffed00,
    0x00ffff04,
    0x00ffff23,
    0x00ffff43,
    0x00ffff62,
    0x00ffff81,
    0x00ffffa1,
    0x00ffffc0,
    0x00ffffe0,
    0x00ffffff,
]
const _LUT_JET = UInt32[
    0x0000007f,
    0x000000ff,
    0x00007fff,
    0x0000ffff,
    0x007fff7f,
    0x00ffff00,
    0x00ff7f00,
    0x00ff0000,
    0x007f0000,
]
const _LUT_BLUES = UInt32[
    0x00f7fbff,
    0x00deebf7,
    0x00c6dbef,
    0x009ecae1,
    0x006baed6,
    0x004292c6,
    0x002171b5,
    0x0008519c,
    0x0008306b,
]
const _LUT_REDS = UInt32[
    0x00fff5f0,
    0x00fee0d2,
    0x00fcbba1,
    0x00fc9272,
    0x00fb6a4a,
    0x00ef3b2c,
    0x00cb181d,
    0x00a50f15,
    0x0067000d,
]
const _LUT_GREENS = UInt32[
    0x00f7fcf5,
    0x00e5f5e0,
    0x00c7e9c0,
    0x00a1d99b,
    0x0074c476,
    0x0041ab5d,
    0x00238b45,
    0x00006d2c,
    0x0000441b,
]
const _LUT_ROMA = UInt32[
    0x007e1700,
    0x00862c06,
    0x008e3c0c,
    0x00964b12,
    0x009d5818,
    0x00a3651e,
    0x00a97223,
    0x00af7e2a,
    0x00b68c32,
    0x00bd9a3c,
    0x00c4aa4a,
    0x00caba5c,
    0x00d0c971,
    0x00d2d789,
    0x00d1e19f,
    0x00cbe8b3,
    0x00c1eac3,
    0x00b2e9cd,
    0x00a1e4d4,
    0x008ddcd7,
    0x0078d2d7,
    0x0064c5d4,
    0x0052b8d0,
    0x0044aacc,
    0x00399dc6,
    0x003190c1,
    0x002b83bc,
    0x002677b7,
    0x00226ab1,
    0x001e5dab,
    0x00184fa5,
    0x0011409f,
    0x00023198,
]
const _LUT_VIK = UInt32[
    0x00001261,
    0x00021f69,
    0x00022b71,
    0x00023779,
    0x00034481,
    0x00045089,
    0x000c5e92,
    0x001b6d9b,
    0x002f7ca6,
    0x00478db1,
    0x00609dbc,
    0x0079adc7,
    0x0092bdd2,
    0x00acccdc,
    0x00c5dbe5,
    0x00dce5e9,
    0x00ece5e1,
    0x00eedacf,
    0x00e9cbb9,
    0x00e2bba4,
    0x00dcab8f,
    0x00d59c7b,
    0x00cf8e68,
    0x00c97f55,
    0x00c37243,
    0x00bc6331,
    0x00b3531f,
    0x00a5400e,
    0x00932e06,
    0x00832106,
    0x00741506,
    0x00660a07,
    0x00590008,
]
const _LUT_ORANGES = UInt32[
    0x00fff5eb, 0x00fee6ce, 0x00fdd0a2, 0x00fdae6b, 0x00fd8d3c, 0x00f16913, 0x00d94801, 0x00a63603, 0x007f2704,
]
const _LUT_PURPLES = UInt32[
    0x00fcfbfd, 0x00efedf5, 0x00dadaeb, 0x00bcbddc, 0x009e9ac8, 0x00807dba, 0x006a51a3, 0x0054278f, 0x003f007d,
]
const _LUT_YLORRD = UInt32[
    0x00ffffcc, 0x00ffeda0, 0x00fed976, 0x00feb24c, 0x00fd8d3c, 0x00fc4e2a, 0x00e31a1c, 0x00b10026,
]
const _LUT_YLGNBU = UInt32[
    0x00ffffd9, 0x00edf8b1, 0x00c7e9b4, 0x007fcdbb, 0x0041b6c4, 0x001d91c0, 0x00225ea8, 0x00253494, 0x00081d58,
]
const _LUT_SEISMIC = UInt32[
    0x0000004d, 0x00000062, 0x00000077, 0x0000008d, 0x000000a9, 0x000000bf, 0x000000d4, 0x000000ea,
    0x000000ff, 0x001f1fff, 0x003d3dff, 0x005c5cff, 0x007a7aff, 0x00a3a3ff, 0x00c2c2ff, 0x00e0e0ff,
    0x00ffffff, 0x00ffe0e0, 0x00ffc2c2, 0x00ffa3a3, 0x00ff7a7a, 0x00ff5c5c, 0x00ff3d3d, 0x00ff1f1f,
    0x00ff0000, 0x00f00000, 0x00e00000, 0x00d10000, 0x00c20000, 0x00ad0000, 0x009e0000, 0x008f0000,
    0x00800000,
]
const _LUT_BWR = UInt32[
    0x000000ff, 0x000f0fff, 0x001f1fff, 0x002e2eff, 0x003e3eff, 0x004d4dff, 0x006262ff, 0x007171ff,
    0x008181ff, 0x009090ff, 0x00a0a0ff, 0x00afafff, 0x00bfbfff, 0x00ceceff, 0x00dedeff, 0x00ededff,
    0x00fcfcff, 0x00ffeded, 0x00ffdede, 0x00ffcece, 0x00ffbfbf, 0x00ffafaf, 0x00ffa0a0, 0x00ff9090,
    0x00ff8181, 0x00ff7171, 0x00ff6262, 0x00ff4d4d, 0x00ff3e3e, 0x00ff2e2e, 0x00ff1f1f, 0x00ff0f0f,
    0x00ff0000,
]
const _LUT_PIYG = UInt32[
    0x008e0152, 0x00c51b7d, 0x00de77ae, 0x00f1b6da, 0x00fde0ef, 0x00f7f7f7, 0x00e6f5d0, 0x00b8e186,
    0x007fbc41, 0x004d9221, 0x00276419,
]
const _LUT_PRGN = UInt32[
    0x0040004b, 0x00762a83, 0x009970ab, 0x00c2a5cf, 0x00e7d4e8, 0x00f7f7f7, 0x00d9f0d3, 0x00a6dba0,
    0x005aae61, 0x001b7837, 0x0000441b,
]
const _LUT_TWILIGHT = UInt32[
    0x00e2d9e2, 0x00d6d7dd, 0x00c2ced4, 0x00aac2cc, 0x0093b4c6, 0x0080a5c3, 0x007297c1, 0x006887be,
    0x006276ba, 0x005f64b5, 0x005e51ad, 0x005d3da1, 0x00592a8f, 0x00511b77, 0x0045135c, 0x00381145,
    0x002f1436, 0x003a113a, 0x004a1342, 0x005f174a, 0x00741e4f, 0x00872750, 0x00983550, 0x00a64550,
    0x00b25652, 0x00bb6958, 0x00c27c63, 0x00c78f72, 0x00cca287, 0x00d1b5a1, 0x00d8c6bd, 0x00ded3d4,
    0x00e2d9e2,
]

"""
    ColormapSpec(id::Int64, reversed::Bool, alpha::Float64)

Closed-world colormap descriptor supporting all 34 built-in colormaps,
`Reverse(cmap)`, and `(cmap, alpha)` tuples (matching Makie).
"""
struct ColormapSpec
    id::Int64
    reversed::Bool
    alpha::Float64
end
ColormapSpec(id::Int64) = ColormapSpec(id, false, 1.0)

"""
    Reverse(cmap)

Reverse any built-in colormap (Makie `Reverse(:viridis)` parity).
"""
struct Reverse
    cmap::ColormapSpec
end
Reverse(s::Symbol) = Reverse(to_colormap_spec(s))
Reverse(r::Reverse) = Reverse(ColormapSpec(r.cmap.id, !r.cmap.reversed, r.cmap.alpha))
Reverse(t::Tuple{Any, Real}) = Reverse(to_colormap_spec(t))

function colormap_id(s::Symbol)::Int64
    s === :viridis && return CMAP_VIRIDIS
    s === :plasma && return CMAP_PLASMA
    s === :inferno && return CMAP_INFERNO
    s === :magma && return CMAP_MAGMA
    s === :cividis && return CMAP_CIVIDIS
    s === :turbo && return CMAP_TURBO
    s === :thermal && return CMAP_THERMAL
    s === :haline && return CMAP_HALINE
    s === :deep && return CMAP_DEEP
    s === :dense && return CMAP_DENSE
    (s === :RdBu || s === :rdbu) && return CMAP_RDBU
    s === :coolwarm && return CMAP_COOLWARM
    s === :balance && return CMAP_BALANCE
    (
        s === :grays ||
            s === :greys ||
            s === :gray ||
            s === :grey ||
            s === :Grays ||
            s === :Greys
    ) && return CMAP_GRAYS
    (s === :Spectral || s === :spectral) && return CMAP_SPECTRAL
    (s === :tab10 || s === :Tab10) && return CMAP_TAB10
    (s === :Set1 || s === :set1) && return CMAP_SET1
    (s === :Dark2 || s === :dark2) && return CMAP_DARK2
    s === :hot && return CMAP_HOT
    s === :jet && return CMAP_JET
    (s === :blues || s === :Blues) && return CMAP_BLUES
    (s === :reds || s === :Reds) && return CMAP_REDS
    (s === :greens || s === :Greens) && return CMAP_GREENS
    s === :roma && return CMAP_ROMA
    s === :vik && return CMAP_VIK
    (s === :Oranges || s === :oranges) && return CMAP_ORANGES
    (s === :Purples || s === :purples) && return CMAP_PURPLES
    (s === :YlOrRd || s === :ylorrd) && return CMAP_YLORRD
    (s === :YlGnBu || s === :ylgnbu) && return CMAP_YLGNBU
    s === :seismic && return CMAP_SEISMIC
    s === :bwr && return CMAP_BWR
    (s === :PiYG || s === :piyg) && return CMAP_PIYG
    (s === :PRGn || s === :prgn) && return CMAP_PRGN
    s === :twilight && return CMAP_TWILIGHT
    error("WasmMakie: unsupported colormap :$s")
end

to_colormap_spec(c::ColormapSpec) = c
to_colormap_spec(s::Symbol) = ColormapSpec(colormap_id(s), false, 1.0)
to_colormap_spec(r::Reverse) = ColormapSpec(r.cmap.id, !r.cmap.reversed, r.cmap.alpha)
function to_colormap_spec(t::Tuple{Any, Real})
    base = to_colormap_spec(t[1])
    return ColormapSpec(base.id, base.reversed, Float64(t[2]))
end
to_colormap_spec(s::AbstractString) = to_colormap_spec(Symbol(s))

function _sample_lut_u32(lut::Vector{UInt32}, t::Float64, alpha::Float64)::NTuple{
    4,
    Float64,
}
    tc = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t)
    n = length(lut)
    pos = tc * Float64(n - 1) + 1.0
    i0 = Int64(floor(pos))
    i1 = Int64(ceil(pos))
    i0 < 1 && (i0 = Int64(1))
    i1 > n && (i1 = Int64(n))
    c0 = _unpack_rgb(lut[i0])
    i0 == i1 && return (c0[1], c0[2], c0[3], alpha)
    w = pos - Float64(i0)
    c1 = _unpack_rgb(lut[i1])
    return (
        c0[1] * (1.0 - w) + c1[1] * w,
        c0[2] * (1.0 - w) + c1[2] * w,
        c0[3] * (1.0 - w) + c1[3] * w,
        alpha,
    )
end

function _lut_for_id(id::Int64)::Vector{UInt32}
    id == CMAP_VIRIDIS && return VIRIDIS
    id == CMAP_PLASMA && return _LUT_PLASMA
    id == CMAP_INFERNO && return _LUT_INFERNO
    id == CMAP_MAGMA && return _LUT_MAGMA
    id == CMAP_CIVIDIS && return _LUT_CIVIDIS
    id == CMAP_TURBO && return _LUT_TURBO
    id == CMAP_THERMAL && return _LUT_THERMAL
    id == CMAP_HALINE && return _LUT_HALINE
    id == CMAP_DEEP && return _LUT_DEEP
    id == CMAP_DENSE && return _LUT_DENSE
    id == CMAP_RDBU && return _LUT_RDBU
    id == CMAP_COOLWARM && return _LUT_COOLWARM
    id == CMAP_BALANCE && return _LUT_BALANCE
    id == CMAP_GRAYS && return _LUT_GRAYS
    id == CMAP_SPECTRAL && return _LUT_SPECTRAL
    id == CMAP_TAB10 && return _LUT_TAB10
    id == CMAP_SET1 && return _LUT_SET1
    id == CMAP_DARK2 && return _LUT_DARK2
    id == CMAP_HOT && return _LUT_HOT
    id == CMAP_JET && return _LUT_JET
    id == CMAP_BLUES && return _LUT_BLUES
    id == CMAP_REDS && return _LUT_REDS
    id == CMAP_GREENS && return _LUT_GREENS
    id == CMAP_ROMA && return _LUT_ROMA
    id == CMAP_VIK && return _LUT_VIK
    id == CMAP_ORANGES && return _LUT_ORANGES
    id == CMAP_PURPLES && return _LUT_PURPLES
    id == CMAP_YLORRD && return _LUT_YLORRD
    id == CMAP_YLGNBU && return _LUT_YLGNBU
    id == CMAP_SEISMIC && return _LUT_SEISMIC
    id == CMAP_BWR && return _LUT_BWR
    id == CMAP_PIYG && return _LUT_PIYG
    id == CMAP_PRGN && return _LUT_PRGN
    return _LUT_TWILIGHT
end

"""
    sample_colormap(spec::ColormapSpec, t::Float64) -> NTuple{4,Float64}
    sample_colormap(spec::ColormapSpec, value::Float64, lo::Float64, hi::Float64) -> NTuple{4,Float64}

Sample a colormap at normalized coordinate `t ∈ [0, 1]` (or data value mapped
through `[lo, hi]`). Non-finite values map to transparent `(0, 0, 0, 0)`.
"""
function sample_colormap(spec::ColormapSpec, t::Float64)::NTuple{4, Float64}
    isfinite(t) || return (0.0, 0.0, 0.0, 0.0)
    tc = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t)
    spec.reversed && (tc = 1.0 - tc)
    return _sample_lut_u32(_lut_for_id(spec.id), tc, spec.alpha)
end

function sample_colormap(
    spec::ColormapSpec,
    value::Float64,
    lo::Float64,
    hi::Float64,
)::NTuple{4, Float64}
    isfinite(value) || return (0.0, 0.0, 0.0, 0.0)
    t = hi == lo ? 0.5 : (value - lo) / (hi - lo)
    return sample_colormap(spec, t)
end

function to_colormap(cmap; n::Int64 = Int64(256))::Vector{NTuple{4, Float64}}
    spec = to_colormap_spec(cmap)
    out = Vector{NTuple{4, Float64}}(undef, n)
    denom = n > 1 ? Float64(n - 1) : 1.0
    for i in 1:n
        out[i] = sample_colormap(spec, Float64(i - 1) / denom)
    end
    return out
end
