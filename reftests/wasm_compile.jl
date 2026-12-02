# WasmTarget v0.6 compile glue — compiles WasmMakie-drawing Julia functions
# to WasmGC modules with `host_modules=["canvas2d"]`.
module WasmCompile

using WasmMakie
import WasmTarget as WT

export compile_with_canvas

"""
    compile_with_canvas(f, argtypes = (); optimize = true, world = Base.get_world_counter()) -> Vector{UInt8}
    compile_with_canvas(functions::Vector; optimize = true, world = Base.get_world_counter()) -> Vector{UInt8}

Compile a WasmMakie drawing function to a WasmGC module via native
`WasmTarget.compile(...; host_modules=["canvas2d"])`.
The legacy 1-element `[(func, arg_types, export_name)]` vector form is also
accepted for backwards compatibility; WasmTarget v0.6 exports the entry
function under `string(nameof(func))` (or its `Base.@ccallable` name).
"""
function compile_with_canvas(@nospecialize(f), argtypes::Tuple = ();
                             optimize::Bool = true,
                             world::UInt = Base.get_world_counter())
    return WT.compile(f, argtypes;
                      optimize = optimize,
                      world = world,
                      host_modules = ["canvas2d"])
end

function compile_with_canvas(functions::Vector;
                             optimize::Bool = true,
                             world::UInt = Base.get_world_counter())
    length(functions) == 1 ||
        error("WasmTarget v0.6 compiles one entry point per module (additional exports use Base.@ccallable)")
    fn, argtypes, _ = functions[1]
    return compile_with_canvas(fn, argtypes; optimize = optimize, world = world)
end

end # module
