using Test
using ExtendableGrids

# reference (manual) face indicators: average cell indicators over adjacent cells
function refind4face_ref(grid, inds::AbstractVector{T}) where {T}
    FC = grid[FaceCells]
    nfaces = num_sources(grid[FaceNodes])
    refind4face = zeros(T, nfaces)
    for f in 1:nfaces
        c1 = FC[1, f]
        c2 = FC[2, f]
        if c2 > 0
            refind4face[f] = (inds[c1] + inds[c2]) / 2
        else
            refind4face[f] = inds[c1]
        end
    end
    return refind4face
end

X = collect(0.0:0.25:1.0)
Y = collect(0.0:0.25:1.0)
grid = simplexgrid(X, Y)

# reference face (n1, n2) of simplexgrid triangles must be the longest edge
function longest_edge_is_reference(grid)
    CN = grid[CellNodes]
    co = grid[Coordinates]
    for c in 1:num_sources(CN)
        e = sum((co[:, CN[1, c]] - co[:, CN[2, c]]) .^ 2)
        for (a, b) in ((CN[2, c], CN[3, c]), (CN[3, c], CN[1, c]))
            if sum((co[:, a] - co[:, b]) .^ 2) > e
                return false
            end
        end
    end
    return true
end
@test longest_edge_is_reference(grid)

ncells = num_sources(grid[CellNodes])
nfaces = num_sources(grid[FaceNodes])
inds = Float64[(c * 7) % 11 for c in 1:ncells]

# ON_CELLS marking
mark0 = max_mark(grid, inds, 0.0)
mark5 = max_mark(grid, inds, 0.5)
mark1 = max_mark(grid, inds, 1.0)

@test mark0 isa Vector{Bool}
@test length(mark0) == nfaces
@test any(mark0) # the (unique) maximum cell is always marked
@test !any(mark1) # theta = 1 never marks (strictly larger than maximum)
@test all(mark5 .<= mark0) # smaller theta marks a superset of larger theta

# compare against manual reference for theta = 0.5
refind4face = refind4face_ref(grid, inds)
@test mark5 == (refind4face .> 0.5 * maximum(refind4face))

# ON_FACES indicators agree with the averaged ON_CELLS result
@test max_mark(grid, refind4face, 0.5; indicator_AT = ON_FACES) == mark5
@test max_mark(grid, refind4face, 0.0; indicator_AT = ON_FACES) == mark0

# bulk_mark still works (regression) after factoring out shared indicator redistribution
@test bulk_mark(grid, inds, 0.5) isa Vector{Bool}
@test length(bulk_mark(grid, inds, 0.5)) == nfaces

# marking output is directly usable as facemarkers in RGB_refine
gref = RGB_refine(grid, copy(mark5))
@test num_sources(gref[CellNodes]) > num_sources(grid[CellNodes])

# bisect_refine: bisection-based formulation of the same rules
# marking all faces = bisect3 in every cell (all faces bisected, 4 children)
gall = bisect_refine(grid, fill(true, nfaces))
@test num_sources(gall[CellNodes]) == 4 * ncells
@test length(gall[CellParents]) == 4 * ncells

# bisect_refine and RGB_refine generate identical grids for the same markers
g1 = RGB_refine(grid, copy(mark5))
g2 = bisect_refine(grid, copy(mark5))
@test g2[Coordinates] == g1[Coordinates]
@test g2[CellNodes] == g1[CellNodes]
@test g2[BFaceNodes] == g1[BFaceNodes]
@test g2[CellParents] == g1[CellParents]

# a single marked face + closure yields a valid conforming refinement
mark_one = zeros(Bool, nfaces)
mark_one[div(nfaces, 2)] = true
g3 = bisect_refine(grid, mark_one)
@test num_sources(g3[CellNodes]) > ncells
@test num_sources(g3[CellNodes]) < 4 * ncells

# theta outside (0, 1) is rejected
@test_throws AssertionError max_mark(grid, inds, 1.5)
@test_throws AssertionError max_mark(grid, inds, -0.1)
