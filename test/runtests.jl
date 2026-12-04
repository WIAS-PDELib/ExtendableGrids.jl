using Test, Aqua, ExplicitImports
using ExampleJuggler


using ExtendableGrids, SHA
using ExtendableGrids: seal!
using AbstractTrees, StatsBase

if isdefined(Base.Docs, :undocumented_names) # Julia >= 1.11
    @testset "undocumented names" begin
        undocnames = Base.Docs.undocumented_names(ExtendableGrids)
        @test isempty(undocnames)
    end
end

@testset "explicitimports" begin
    @test ExplicitImports.check_no_implicit_imports(ExtendableGrids) === nothing
    @test ExplicitImports.check_all_explicit_imports_via_owners(ExtendableGrids) === nothing
    @test ExplicitImports.check_no_stale_explicit_imports(ExtendableGrids) === nothing
    @test ExplicitImports.check_all_qualified_accesses_via_owners(ExtendableGrids) === nothing
    @test ExplicitImports.check_no_self_qualified_accesses(ExtendableGrids) === nothing
    @static if VERSION >= v"1.11.0"
        @test ExplicitImports.check_all_explicit_imports_are_public(ExtendableGrids) == nothing
        @test ExplicitImports.check_all_qualified_accesses_are_public(
            ExtendableGrids,
            ignore = (
                :Forward,
                # See https://github.com/JuliaVTK/VTKBase.jl/pull/15
                :VTK_HEXAHEDRON,
                :VTK_LINE,
                :VTK_QUAD,
                :VTK_TETRA,
                :VTK_TRIANGLE,
                # will be exported on julia  1.14
                :getrowval,
            )
        ) === nothing
    end
end

@testset "Aqua" begin
    Aqua.test_ambiguities([ExtendableGrids, Base, Core], exclude = [view, ==, StatsBase.TestStat, copyto!])
    Aqua.test_unbound_args(ExtendableGrids)
    Aqua.test_undefined_exports(ExtendableGrids)
    Aqua.test_project_extras(ExtendableGrids)
    Aqua.test_stale_deps(ExtendableGrids, ignore = [:Bijections, :UUIDs])
    Aqua.test_deps_compat(ExtendableGrids)
    Aqua.test_piracies(ExtendableGrids, treat_as_own = [AbstractTrees.children])
    Aqua.test_persistent_tasks(ExtendableGrids)
end


testinputdir(fname) = joinpath(pkgdir(ExtendableGrids), "test", "testinputs", fname)

@static if VERSION < v"1.12.0"
    function mytempname(; suffix = "", cleanup = true)
        return tempname(; cleanup = false) * suffix
    end
    function myrm(fname)
        if !Sys.iswindows()
            rm(fname)
        end
    end
else
    const mytempname = tempname
    myrm(fname) = nothing
end


@testset "Constructors" begin
    # test whether the show() function throws an error
    @test show(ExtendableGrid{Float64, Int32}()) === nothing
end

@testset "Geomspace" begin
    function test_geomspace()
        X1 = geomspace(2.0, 3.0, 0.2, 0.2)
        X2 = collect(2:0.2:3)
        @assert X1 ≈ X2
        X1 = geomspace(2.0, 3.0, 0.1, 0.2)
        X2 = geomspace(2.0, 3.0, 0.2, 0.1)

        X1 = geomspace(2.0, 3.0, 1.0e-5, 0.2)
        X2 = geomspace(2.0, 3.0, 0.2, 1.0e-5)
        (X1[2] - X1[1]) ≈ (X2[end] - X2[end - 1]) &&
            (X2[2] - X2[1]) ≈ (X1[end] - X1[end - 1])
    end

    function test_geomspace1(n, h0, h1)
        for i in 1:n
            X = geomspace(0, 1, h0 * rand(), h1 * rand())
        end
        true
    end

    @test test_geomspace()
    @test test_geomspace1(100, 0.01, 0.01)
    @test test_geomspace1(100, 0.01, 0.1)
    @test test_geomspace1(100, 0.1, 0.01)
    @test test_geomspace1(100, 0.001, 0.1)

    @test length(geomspace(0, 1, 0.01, 0.1)) == 27
    @test length(geomspace(0, 1, 0.001, 0.1)) == 47
    @test length(geomspace(0, 1, 0.0001, 0.1)) == 68
    @test length(geomspace(0, 1, 0.00001, 0.1)) == 90
end

@testset "Basic" begin
    nodes = [
        0.0 1;
        1 0;
        0 1;
        1 1
    ]'

    cells = [
        1 2 3;
        2 3 4
    ]'

    cellmat = [1, 1]
    bfaces = [
        1 2;
        1 3;
        2 4
    ]'

    bfacemat = [1, 1]

    grid = simplexgrid(nodes, cells, cellmat, bfaces, bfacemat)
    @test isconsistent(grid)

    grid = simplexgrid(nodes, cells, cellmat, bfaces)
    @test isconsistent(grid)
    seal!(grid)
    @test isconsistent(grid)

    grid = simplexgrid(nodes, cells, cellmat)
    @test isconsistent(grid)
    seal!(grid)
    @test isconsistent(grid)

    grid = simplexgrid(nodes, cells)
    @test isconsistent(grid)
    seal!(grid)
    @test isconsistent(grid)

    @test let
        nodes = [
            0.0 1;
            1 0;
            0 1;
            1 1;
            1 2;
            2 4
        ]'

        cells = [
            1 2 3;
            2 3 4
        ]'

        cellmat = [1, 1]
        bfaces = [
            1 2;
            1 3;
            2 4
        ]'

        bfacemat = [1, 1]

        grid = simplexgrid(nodes, cells, cellmat, bfaces, bfacemat)
        !isconsistent(grid; warnonly = true)
    end

    function test_prepare_edges()
        ## Compared with pdelib; have more of these
        nodes = [
            0.0 1;
            1 0;
            0 1;
            1 1
        ]'

        cells = [
            1 2 3;
            2 3 4
        ]'

        cellmat = [1, 1]
        bfaces = [
            1 2;
            1 3;
            2 4
        ]'

        bfacemat = [1, 1]

        grid = simplexgrid(nodes, cells, cellmat, bfaces, bfacemat)

        grid[CellEdges] == Int32[1 2; 2 4; 3 5] &&
            grid[FaceNodes] == Int32[1 2 3 3 4; 2 3 1 4 2] &&
            grid[EdgeCells] == Int32[1 1 1 2 2; 0 2 0 0 0]
    end
    @test test_prepare_edges()

    @test let
        g = simplexgrid(0:10)
        bfc = g[BFaceCells]
        bfc[1, 1] == 1 && bfc[1, 2] == 10
    end

    @test let
        g = simplexgrid(0:10)
        bfn = g[BFaceNormals]
        bfn == [-1.0 1.0]
    end

    @test let
        g = simplexgrid(0:2, 0:2)
        bfn = g[BFaceNormals]
        bfn == [
            0.0 -1.0;
            -1.0 0.0;
            0.0 -1.0;
            1.0 0.0;
            0.0 1.0;
            -1.0 0.0;
            1.0 0.0;
            0.0 1.0
        ]'
    end

    @test let
        g = simplexgrid(0:2, 0:2)
        bfc = g[BFaceCells]
        tryfix(bfc) == [1 2 3 3 6 6 7 8;]
    end

    @test let
        X = [0 0; 2 0; 1 2; 1 0.5]'
        C = [1 2 4; 2 3 4; 3 1 4]'
        CR = ones(Int, 3)
        F = [1 2; 2 3; 3 1]'
        FR = [1, 2, 3]
        g = simplexgrid(X, C, CR, F, FR)
        bfc = g[BFaceCells]
        tryfix(bfc) == [1 2 3;]
    end
end

@testset "Common grids" begin
    include("test_commongrids.jl")
end

@testset "Volumes" begin
    include("test_volumes.jl")
end

@testset "Base.map" begin
    X = 0:0.1:1
    fx(x) = x
    fxy(x, y) = x + y
    fxyz(x, y, z) = x + y + z
    fv(v) = sum(v)
    gx = simplexgrid(X)
    gxy = simplexgrid(X, X)
    gxyz = simplexgrid(X, X, X)
    @test map(fx, gx) == map(fv, gx)
    @test map(fxy, gxy) == map(fv, gxy)
    @test map(fxyz, gxyz) == map(fv, gxyz)

    vfx(x) = [x]
    vfxy(x, y) = [x, y]
    vfxyz(x, y, z) = [x, y, z]
    vfv(v) = v
    @test map(vfx, gx) == map(x -> [vfv(x)], gx)
    @test map(vfxy, gxy) == map(vfv, gxy)
    @test map(vfxyz, gxyz) == map(vfv, gxyz)
end

function testrw(grid, format; compare_kwargs = (confidence = :full,), kwargs...)
    #@warn format
    ftmp = mytempname(; suffix = "." * format, cleanup = true)
    write(ftmp, grid; kwargs...)
    grid1 = simplexgrid(ftmp)
    myrm(ftmp)
    return seemingly_equal(grid1, grid; compare_kwargs...)
end

@testset "Read/Write sg" begin
    X = collect(0:0.05:1)
    for version in [v"2.1", v"2.2"]
        @test testrw(simplexgrid(X), "sg"; version)
        @test testrw(simplexgrid(X, X), "sg"; version)
        @test testrw(simplexgrid(X, X, X), "sg"; version)
    end
end

@testset "Read/Write dom" begin
    X = collect(0:0.05:1)
    @test testrw(simplexgrid(X, X), "dom"; compare_kwargs = (sort = true, skipkeys = [XCoordinates, YCoordinates, BRegionDomCode]))
end

@testset "Read ele" begin
    g = simplexgrid(testinputdir("cube.1.ele"))
    @test num_nodes(g) == 156
    @test num_cells(g) == 537
    @test first.(extrema(g)) ≈ zeros(3)
    @test last.(extrema(g)) ≈ ones(3)

    g = simplexgrid(testinputdir("cubecut3x3.1.ele"))
    @test num_nodes(g) == 657
    @test num_cells(g) == 2622
    @test first.(extrema(g)) ≈ fill(0, 3)
    @test last.(extrema(g)) ≈ fill(10, 3)
end

@testset "rectnd" begin
    function rect1d()
        X = collect(0:0.1:1)
        g = simplexgrid(X)
        rect!(g, [0.3], [0.6]; region = 2, bregions = [3, 4])
    end

    function rect2d()
        X = collect(0:0.1:1)
        g = simplexgrid(X, X)
        rect!(g, [0.3, 0.3], [0.6, 0.6]; region = 2, bregions = [3, 4, 5, 6])
    end

    function rect3d()
        X = collect(0:0.1:1)
        g = simplexgrid(X, X, X)
        rect!(g, [0.3, 0.3, 0.4], [0.6, 0.6, 0.7]; region = 2, bregion = 8)
        g
    end

    @test numbers_match(rect1d(), 11, 10, 4)
    @test numbers_match(rect2d(), 121, 200, 52)
    @test numbers_match(rect3d(), 1331, 6000, 1308)
end

@testset "subgrid+extrusion" begin
    function subgen(; region = 1, h = 0.2)
        X = collect(-1:h:2)
        Y = collect(0:h:1)
        Z = collect(0:h:2)
        g = simplexgrid(X, Y, Z)
        # Mark all boundaries as region 1
        bfacemask!(g, [-1, 0, 0], [2, 1, 2], 1; allow_new = false)

        # Default cell region is 1
        # Mark cut-out regions as 2
        cellmask!(g, [-1, 0, 0], [0, 1, 1], 2)
        cellmask!(g, [1, 0, 0], [2, 1, 1], 2)
        # Mark interior region 3 with region 2
        cellmask!(g, [-0.75, 0.25, 0.25], [-0.25, 0.75, 0.75], 3)

        # add new interface elements
        bfacemask!(g, [-1, 0, 1], [2, 1, 1], 3; allow_new = true)
        bfacemask!(g, [0, 0, 0], [0, 1, 1], 3; allow_new = true)
        bfacemask!(g, [1, 0, 0], [1, 1, 1], 3; allow_new = true)

        # return subgrid of region 1
        subgrid(g, [region])
    end
    sub2 = subgen(; region = 3)

    @test numbers_match(subgen(), 756, 3000, 950)
    @test isconsistent(subgen())

    #fix 129 part 1
    X = range(0, 1, length = 11)
    grid = simplexgrid(X, X)
    rect!(grid, [0.1, 0.1], [0.9, 0.9], region = 2, bregions = [1, 2, 3, 4])
    gsub = subgrid(grid, [2])
    @test size(gsub[CellEdges]) == (3, 128)

    #fix 129 part 2
    X = collect(0:1:18)
    Y = collect(0:0.5:8)
    grid = simplexgrid(X, Y)
    rect!(grid, [4, 0.0], [14, 2.5]; region = 2)
    rect!(grid, [4, 5.5], [14, 8.0]; region = 2, bregions = [3, 3, 3, 3])
    bfacemask!(grid, [0, 0], [4, 0], 4)
    bfacemask!(grid, [0, 8], [4, 8], 4)

    gsub = subgrid(grid, [1])
    @test size(gsub[CellEdges]) == (3, 376)


    X = collect(0:0.25:1)
    gxy = simplexgrid(X, X)
    gxyz = simplexgrid(gxy, X)
    g = simplexgrid(X, X, X)
    @test isconsistent(gxyz)
    @test numbers_match(gxyz, 125, 384, 192)
    @test g[Coordinates] ≈ gxyz[Coordinates]
end


@testset "ParentGridRelation-SubGrid" begin
    ## generate a subgrid
    grid = grid_unitsquare(Triangle2D)
    grid[CellRegions] = Int32[1, 2, 2, 1]
    sgrid = subgrid(grid, [1])
    @test isconsistent(sgrid)
    @test sgrid[ParentGridRelation] == SubGrid{ON_CELLS}

    ## check if CellParents are assigned correctly
    @test sgrid[CellParents] == [1, 4]

    ## check if FaceNodes couple correctly with FaceNodes in parent grid
    facenodes = sgrid[FaceNodes]
    bfacenodes = sgrid[BFaceNodes]
    parentnodes = sgrid[NodeInParent]
    parentfaces = sgrid[FaceParents]
    parentbfaces = sgrid[BFaceParents]
    @test all(parentnodes[facenodes] .== grid[FaceNodes][:, parentfaces])
    @test all(parentnodes[bfacenodes] .== grid[BFaceNodes][:, parentbfaces])
end

@testset "ParentGridRelation-RefinedGrid" begin
    ## generate a refined
    grid = grid_unitsquare(Triangle2D)
    @test isconsistent(grid)

    ## check uniform refinement
    rgrid = uniform_refine(grid)
    @test isconsistent(rgrid)
    @test rgrid[ParentGridRelation] == RefinedGrid

    ## check if CellParents and BFaceParents are set
    @test length(rgrid[CellParents]) == 4 * num_cells(grid)
    @test length(rgrid[BFaceParents]) == 2 * num_bfaces(grid)

    ## check barycentric refinement
    rgrid = barycentric_refine(grid)
    @test isconsistent(rgrid)
    @test rgrid[ParentGridRelation] == RefinedGrid

    ## check if CellParents and BFaceParents are set
    @test length(rgrid[CellParents]) == 3 * num_cells(grid)
    @test length(rgrid[BFaceParents]) == num_bfaces(grid)


end


@testset "Adaptive refinement marking" begin
    include("test_adaptive_refinement.jl")
end


@testset "        BinnedPointList" begin
    include("testbinned.jl")
end

function tglue(; dim = 2, breg = 0)
    X1 = linspace(0, 1, 5)
    Y1 = linspace(0, 1, 5)
    Z1 = linspace(0, 1, 5)

    X2 = linspace(1, 2, 5)
    Y2 = linspace(0, 0.5, 3)
    Z2 = linspace(0, 0.5, 3)

    if dim == 1
        g1 = simplexgrid(X1)
        g2 = simplexgrid(X2)
    end

    if dim == 2
        g1 = simplexgrid(X1, Y1)
        g2 = simplexgrid(X2, Y2)
    end

    if dim == 3
        g1 = simplexgrid(X1, Y1, Z1)
        g2 = simplexgrid(X2, Y2, Z2)
    end

    grid = glue(g1, g2; interface = breg)
    @test isconsistent(grid)
    return grid
end

@testset "Glue" begin
    @test numbers_match(tglue(; dim = 1, breg = 0), 9, 8, 2)
    @test numbers_match(tglue(; dim = 1, breg = 1), 9, 8, 3)
    @test numbers_match(tglue(; dim = 2, breg = 0), 37, 48, 24)
    @test numbers_match(tglue(; dim = 2, breg = 1), 37, 48, 26)
    @test numbers_match(tglue(; dim = 3, breg = 0), 161, 480, 256)
    @test numbers_match(tglue(; dim = 3, breg = 1), 161, 480, 264)
end

include("tritet.jl")

include("gmsh.jl")

include("partitioning.jl")

ExampleJuggler.verbose!(true)

@testset "Examples" begin
    @testscripts(joinpath(@__DIR__, "..", "examples"), ["examples1d.jl", "examples2d.jl", "examples3d.jl", "gmsh.jl"])
end

function voronoitest()
    g = simplexgrid(0:0.1:1)
    @test g[VoronoiFaceCenters] ≈ [0.05 0.15 0.25 0.35 0.45 0.55 0.65 0.75 0.85 0.95]
    g = simplexgrid(0:0.5:1, 0:0.5:1)
    # compare order-independently (column order depends on face numbering)
    centers = [
        0.25 0.5 0.25 0.25 0.0 0.75 1.0 0.75 0.75 0.5 0.25 0.25 0.0 1.0 0.75 0.75;
        0.0 0.25 0.25 0.5 0.25 0.0 0.25 0.25 0.5 0.75 0.75 1.0 0.75 0.75 0.75 1.0
    ]
    sorted_keys(M) = sort([M[1, j] + 1000 * M[2, j] for j in 1:size(M, 2)])
    return @test sorted_keys(g[VoronoiFaceCenters]) ≈ sorted_keys(centers)
end

@testset "Voronoi" begin
    voronoitest()
end

@testset "Grid Stuff" begin
    include("test_gridstuff.jl")
    run_grid_tests()
end

@testset "Interpolations" begin
    X_from = collect(0:0.1:1)
    X_to = collect(0:0.02:1)

    grid_from = simplexgrid(X_from)
    grid_to = simplexgrid(X_to)
    u_from = map((x) -> x, grid_from)
    u_to_exact = map((x) -> x, grid_to)
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact

    u_from = Matrix(hcat(u_from, u_from)')
    u_to_exact = Matrix(hcat(u_to_exact, u_to_exact)')
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact

    grid_from = simplexgrid(X_from, X_from)
    grid_to = simplexgrid(X_to, X_to)
    u_from = map((x, y) -> x + y, grid_from)
    u_to_exact = map((x, y) -> x + y, grid_to)
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact

    u_from = Matrix(hcat(u_from, u_from)')
    u_to_exact = Matrix(hcat(u_to_exact, u_to_exact)')
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact

    grid_from = simplexgrid(X_from, X_from, X_from)
    grid_to = simplexgrid(X_to, X_to, X_to)
    u_from = map((x, y, z) -> x + y + z, grid_from)
    u_to_exact = map((x, y, z) -> x + y + z, grid_to)
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact

    u_from = Matrix(hcat(u_from, u_from)')
    u_to_exact = Matrix(hcat(u_to_exact, u_to_exact)')
    u_to = interpolate(grid_to, u_from, grid_from)
    @test u_to ≈ u_to_exact
end

@testset "writeVTK" begin
    X = collect(-1:1.0:1)
    Y = collect(-1:1.0:1)
    Z = collect(-2:1.0:2)
    g = simplexgrid(X, Y, Z)

    nx = num_nodes(g)
    nc = num_cells(g)

    # ensure calculation of these data is free of roundoff errors
    point_data = map((x, y, z) -> (x + y + z), g)
    field_data = [1.0, 2, 3, 4, 5, 6]
    tempvtu = mytempname(suffix = ".vtu", cleanup = true)

    writeVTK(
        tempvtu, g;
        cellregions = g[CellRegions],
        point_data = point_data,
        field_data = field_data
    )

    sha_code = open(tempvtu) do f
        sha256(f)
    end |> bytes2hex

    myrm(tempvtu)

    @test sha_code == "9596c59f6b0870dd4a42a7a48725c2257f260757e15cc5ac433e5e8e235659d9"
end


notebooks = ["pluto-partitioning.jl"]
@testset "Notebooks" begin
    @testscripts(joinpath(@__DIR__, "..", "examples"), notebooks)
end


@testset "trim!" begin

    grid = grid_unitcube(Tetrahedron3D)

    component_list = [
        BEdgeAssemblyGroups,
        BEdgeEdges,
        BEdgeGeometries,
        BEdgeNodes,
        BEdgeRegions,
        BEdgeVolumes,
        BFaceAssemblyGroups,
        BFaceCellPos,
        BFaceCells,
        BFaceEdges,
        BFaceEdgeSigns,
        BFaceFaces,
        BFaceNodesCanonical,
        BFaceNormals,
        BFaceVolumes,
        CellAssemblyGroups,
        CellEdges,
        CellEdgeSigns,
        CellFaceOrientations,
        CellFaces,
        CellFaceSigns,
        CellVolumes,
        EdgeAssemblyGroups,
        EdgeCells,
        EdgeGeometries,
        EdgeNodes,
        EdgeRegions,
        EdgeTangents,
        EdgeVolumes,
        FaceAssemblyGroups,
        FaceCells,
        FaceEdges,
        FaceEdgeSigns,
        FaceGeometries,
        FaceNodes,
        FaceNormals,
        FaceRegions,
        FaceVolumes,
        NodeCells,
        NodeEdges,
        NodeFaces,
        NodePatchGroups,
        NumBEdgeRegions,
        NumBFaceRegions,
        NumCellRegions,
        UniqueBEdgeGeometries,
        UniqueBFaceGeometries,
        UniqueCellGeometries,
        UniqueEdgeGeometries,
        UniqueFaceGeometries,
    ]

    # init components
    for c in component_list
        grid[c]
    end

    # trim all components, except a few
    grid = ExtendableGrids.trim(grid, keep = [BFaceNormals, NodeCells])

    @test haskey(grid, BFaceNormals)
    @test haskey(grid, NodeCells)

    # trim everything
    grid = ExtendableGrids.trim(grid)

    @test all([!haskey(grid, c) for c in component_list])
end

@testset "cluster sequence independence (#24)" begin
    # components produced by the face/edge/bedge generator clusters (A, B, B2, C, D)
    cluster_components = [
        FaceNodes, FaceGeometries, FaceCells, CellFaces, CellFaceSigns,
        FaceEdges, FaceEdgeSigns,
        EdgeNodes, EdgeGeometries, EdgeRegions, EdgeCells, CellEdges, CellEdgeSigns,
        BFaceFaces, BFaceNodes, BFaceNodesCanonical,
        BEdgeNodes, BEdgeEdges, BFaceEdges, BFaceEdgeSigns,
    ]
    same_component(a, b) = typeof(a) == typeof(b) &&
        (a isa VariableTargetAdjacency ? a == b : collect(a) == collect(b))

    for makegrid in (
            (() -> simplexgrid(0:0.5:1)),
            (() -> simplexgrid(0:0.5:1, 0:0.5:1)),
            (() -> grid_unitsquare(Quadrilateral2D)),
            (() -> grid_unitcube(Tetrahedron3D)),
        )
        # sequence A: cluster components requested in forward order
        gA = makegrid()
        for c in cluster_components
            gA[c]
        end

        # sequence B: cluster components requested in reverse order
        gB = makegrid()
        for c in Iterators.reverse(cluster_components)
            gB[c]
        end

        for c in cluster_components
            @test same_component(gA[c], gB[c])
        end

        # BEdgeNodes must not alias BFaceNodes
        @test !(gB[BEdgeNodes] === gB[BFaceNodes])

        # edge cluster must not alias cell/face cluster arrays
        @test !(gB[EdgeNodes] === gB[FaceNodes])
        @test !(gB[EdgeNodes] === gB[CellNodes])
        @test !(gB[CellEdges] === gB[CellFaces])

        # consistency of BFaceEdges/BFaceEdgeSigns with bface-local edge orientation
        bedges = gB[BEdgeNodes]
        bfaceedges = gB[BFaceEdges]
        signs = gB[BFaceEdgeSigns]
        bfacenodes = gB[BFaceNodes]
        bfacegeoms = gB[BFaceGeometries]
        @test num_sources(bfaceedges) == num_bfaces(gB)
        for bface in 1:num_bfaces(gB)
            cen = local_celledgenodes(bfacegeoms[bface])
            for k in 1:num_targets(bfaceedges, bface)
                bedge = bfaceedges[k, bface]
                @test bedge > 0
                n1 = bfacenodes[cen[1, k], bface]
                n2 = bfacenodes[cen[2, k], bface]
                if signs[k, bface] == 1
                    @test (bedges[1, bedge], bedges[2, bedge]) == (n1, n2)
                else
                    @test signs[k, bface] == -1
                    @test (bedges[1, bedge], bedges[2, bedge]) == (n2, n1)
                end
            end
        end

        # BFaceNodesCanonical provides the face-ordered view of BFaceNodes
        @test !(gB[BFaceNodesCanonical] === gB[BFaceNodes])
        @test collect(gB[BFaceNodesCanonical]) == collect(gB[FaceNodes][:, gB[BFaceFaces]])
    end

    # BFaceNodes with non-canonical node order must survive all component
    # accesses unmodified; canonical consumers must see the face node order
    for makegrid in (
            (() -> simplexgrid(0:1.0, 0:1.0)),
            (() -> simplexgrid(0:1.0, 0:1.0, 0:1.0)),
        )
        g0 = makegrid()
        g0[BFaceFaces]
        bfacenodes = copy(g0[BFaceNodes])
        bfaceregions = copy(g0[BFaceRegions])

        # reverse the node order of every bface column
        flipped = bfacenodes[(size(bfacenodes, 1)):-1:1, :]
        g = simplexgrid(
            g0[Coordinates], g0[CellNodes], g0[CellRegions], flipped, bfaceregions
        )
        g[BFaceNodesCanonical]
        g[BFaceEdges]
        g[BFaceEdgeSigns]
        g[BEdgeNodes]
        g[BEdgeEdges]
        regions = unique(g[BFaceRegions])
        # project=false: the 1D projection in subgrid re-sorts NodeParents
        # independently of the cell node numbering
        sg = subgrid(g, regions; boundary = true, project = false)

        # the provided BFaceNodes are never replaced or modified
        @test g[BFaceNodes] === flipped
        @test collect(g[BFaceNodes]) == collect(flipped)

        # canonical view agrees with the linked faces, not with flipped input
        ff = g[BFaceFaces]
        fn = g[FaceNodes]
        @test collect(g[BFaceNodesCanonical]) == collect(fn[:, ff])

        # boundary subgrid cells are built from the canonical view
        np = sg[NodeParents]
        cp = sg[CellParents]
        for k in 1:num_cells(sg)
            @test collect(np[sg[CellNodes][:, k]]) ==
                collect(g[BFaceNodesCanonical][:, cp[k]])
        end
    end

    # 1D: no edges at all
    g = simplexgrid(0:1.0)
    @test size(g[BFaceEdges]) == (0, num_bfaces(g))
    @test size(g[BFaceEdgeSigns]) == (0, num_bfaces(g))

    # externally provided bedgenodes define the boundary edge numbering
    # and must never be modified or renumbered
    for makegrid in (
            (() -> simplexgrid(0:1.0, 0:1.0)),
            (() -> simplexgrid(0:1.0, 0:1.0, 0:1.0)),
        )
        g0 = makegrid()
        bedges = g0[BEdgeNodes]
        nbedges = size(bedges, 2)

        # reversed order, flipped orientation
        ext = bedges[:, end:-1:1][[2; 1], :]
        bedgeregions = Int32[mod1(b, 3) for b in 1:nbedges]
        g = simplexgrid(
            g0[Coordinates], g0[CellNodes], g0[CellRegions],
            g0[BFaceNodes], g0[BFaceRegions], ext, bedgeregions
        )

        @test g[BEdgeNodes] === ext
        @test num_bedges(g) == nbedges
        @test length(g[BEdgeRegions]) == nbedges

        # BEdgeEdges maps external bedges to global edges with matching node pairs
        xEdgeNodes = g[EdgeNodes]
        for j in 1:nbedges
            edge = g[BEdgeEdges][j]
            @test (
                min(xEdgeNodes[1, edge], xEdgeNodes[2, edge]),
                max(xEdgeNodes[1, edge], xEdgeNodes[2, edge]),
            ) ==
                (min(ext[1, j], ext[2, j]), max(ext[1, j], ext[2, j]))
        end

        # BFaceEdges/BFaceEdgeSigns refer to the external numbering
        bfaceedges = g[BFaceEdges]
        signs = g[BFaceEdgeSigns]
        bfacenodes = g[BFaceNodes]
        bfacegeoms = g[BFaceGeometries]
        @test g[BEdgeNodes] === ext
        for bface in 1:num_bfaces(g)
            cen = local_celledgenodes(bfacegeoms[bface])
            for k in 1:num_targets(bfaceedges, bface)
                bedge = bfaceedges[k, bface]
                @test bedge > 0
                n1 = bfacenodes[cen[1, k], bface]
                n2 = bfacenodes[cen[2, k], bface]
                if signs[k, bface] == 1
                    @test (ext[1, bedge], ext[2, bedge]) == (n1, n2)
                else
                    @test (ext[1, bedge], ext[2, bedge]) == (n2, n1)
                end
            end
        end

        # incompatible bedgenodes are rejected
        bad = copy(ext)
        bad[2, 1] += 100
        gb = simplexgrid(
            g0[Coordinates], g0[CellNodes], g0[CellRegions],
            g0[BFaceNodes], g0[BFaceRegions], bad, bedgeregions
        )
        @test_throws ErrorException gb[BEdgeEdges]

        # a subset of boundary edges is fine, missing edges yield zero entries
        gs = simplexgrid(
            g0[Coordinates], g0[CellNodes], g0[CellRegions],
            g0[BFaceNodes], g0[BFaceRegions], ext[:, 1:2], bedgeregions[1:2]
        )
        @test gs[BEdgeNodes] == ext[:, 1:2]
        gs[BEdgeEdges]
        gs[BFaceEdges]
        @test any(==(0), vec(gs[BFaceEdges]))
    end
end
