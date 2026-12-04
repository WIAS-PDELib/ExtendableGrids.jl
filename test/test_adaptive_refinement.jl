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

# bisect_refine: consecutive bisections of the reference face
# marking all faces = bisect3 in every cell (all faces bisected, 4 children)
gall = bisect_refine(grid, fill(true, nfaces))
@test num_sources(gall[CellNodes]) == 4 * ncells
@test length(gall[CellParents]) == 4 * ncells

# bisect3 refines the same faces as red (same midpoints) but differs in how
# the center quad is triangulated: bisect3 retains the median of the
# reference face, red connects the midpoints of the other two faces
g1 = RGB_refine(grid, copy(mark5))
g2 = bisect_refine(grid, copy(mark5))
@test g2[Coordinates] == g1[Coordinates]
@test g2[BFaceNodes] == g1[BFaceNodes]
@test g2[CellParents] == g1[CellParents]

gred = RGB_refine(grid, fill(true, nfaces))
@test gall[Coordinates] == gred[Coordinates]
@test gall[CellNodes] != gred[CellNodes]

# the median between the apex and the reference face midpoint is a child edge
CN0 = grid[CellNodes]
co0 = grid[Coordinates]
function find_node(g, x)
    for j in 1:size(g[Coordinates], 2)
        all(isapprox.(g[Coordinates][:, j], x)) && return j
    end
    error("node not found")
end
c = 1
n1, n2, n3 = CN0[1, c], CN0[2, c], CN0[3, c]
m12 = find_node(gall, (co0[:, n1] + co0[:, n2]) / 2)
m13 = find_node(gall, (co0[:, n1] + co0[:, n3]) / 2)
m23 = find_node(gall, (co0[:, n2] + co0[:, n3]) / 2)
kids = [gall[CellNodes][:, j] for j in findall(==(c), gall[CellParents])]
@test length(kids) == 4
@test any(n3 in kid && m12 in kid for kid in kids)
@test !any(m13 in kid && m23 in kid for kid in kids)

# bisect1/bisect2 coincide with the green/blue patterns, bisect3 does not match red
for mf in ([true, false, false], [true, true, false], [true, false, true], [false, false, false])
    @test ExtendableGrids.bisect_refinement_rule(Triangle2D, copy(mf)) ==
          ExtendableGrids.RGB_refinement_rule(Triangle2D, copy(mf))
end
@test ExtendableGrids.bisect_refinement_rule(Triangle2D, [true, true, true]) !=
      ExtendableGrids.RGB_refinement_rule(Triangle2D, [true, true, true])

# a single marked face + closure yields a valid conforming refinement
mark_one = zeros(Bool, nfaces)
mark_one[div(nfaces, 2)] = true
g3 = bisect_refine(grid, mark_one)
@test num_sources(g3[CellNodes]) > ncells
@test num_sources(g3[CellNodes]) < 4 * ncells

# theta outside (0, 1) is rejected
@test_throws AssertionError max_mark(grid, inds, 1.5)
@test_throws AssertionError max_mark(grid, inds, -0.1)
