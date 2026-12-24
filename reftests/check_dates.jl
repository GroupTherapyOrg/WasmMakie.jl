# Compares tick positions and labels of random date and time ranges with Makie.
#
#   julia --project=<env with CairoMakie and WasmMakie> reftests/check_dates.jl

import CairoMakie, WasmMakie
using Dates, Random
const Makie = CairoMakie.Makie
const W = WasmMakie

function differs(lo, hi, T, k)
    conv = Makie.DateTimeConversion(T)
    auto = Makie.automatic
    v, l = try
        Makie.get_ticks(conv, T === Time || k == 5 ? auto : Makie.DateTimeTicks(k), identity, auto, lo, hi)
    catch err
        return "Makie fails"
    end
    a, b = W._date_ticks(k, W.TickFormat(W.FORMAT_AUTO, "", -1, ""), lo, hi, T === Time)
    b = [t.text for t in b]
    (Float64.(v) == a && String.(l) == b) && return ""
    return string(T, " ", lo, " ", hi, " ", k, "\n  Makie: ", v, " ", l, "\n  ours:  ", a, " ", b)
end
function run_checks(n)
    rng = MersenneTwister(1)
    bad = failed = 0
    for i in 1:n
        time = i % 4 == 0
        if time
            a = rand(rng) * 8.64e13
            lo, hi = a, min(a + 10.0^(rand(rng) * 7 + 7), 8.64e13)
        else
            lo = Float64(Dates.value(DateTime(1500 + rand(rng, 1:800), rand(rng, 1:12), rand(rng, 1:28)))) +
                rand(rng) * 8.64e7
            hi = lo + 10.0^(rand(rng) * 12.5 + 0.8)
        end
        s = differs(lo, hi, time ? Time : DateTime, i % 7 == 0 && !time ? 8 : 5)
        s == "Makie fails" ? (failed += 1) : isempty(s) || ((bad += 1) <= 6 && println(s))
    end
    println("$n ranges, $bad differ, Makie fails on $failed")
    return bad
end
exit(run_checks(20_000) == 0 ? 0 : 1)
