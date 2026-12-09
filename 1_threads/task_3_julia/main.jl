using Base.Threads

function main()
    tokens = split(read(stdin, String))
    length(tokens) >= 2 || error("INVALID")
    numbers = parse.(Int, tokens)
    n, k = numbers[1:2]
    1 <= n <= 3000 && 1 <= k <= min(n, 32) || error("INVALID")
    nthreads() >= k || error("Запустите Julia с --threads=$k или больше")
    length(numbers) == 2 + 4n || error("INVALID")
    rectangles = [Tuple(numbers[3+4i:6+4i]) for i in 0:n-1]
    for (x1, y1, x2, y2) in rectangles
        x1 < x2 && y1 < y2 && all(-1000000 <= x <= 1000000 for x in (x1,y1,x2,y2)) || error("INVALID")
    end
    overlaps(a,b) = max(a[1], b[1]) < min(a[3], b[3]) && max(a[2], b[2]) < min(a[4], b[4])
    workers = map(1:k) do r
        Threads.@spawn begin
            local found_pairs = Tuple{Int,Int}[]
            for i in r:k:n, j in i+1:n
                overlaps(rectangles[i], rectangles[j]) && push!(found_pairs, (i,j))
            end
            found_pairs
        end
    end
    pairs = sort!(reduce(vcat, fetch.(workers)))
    sequential = [(i,j) for i in 1:n for j in i+1:n if overlaps(rectangles[i],rectangles[j])]
    pairs == sequential || error("Sequential check failed")
    println(length(pairs))
    for (i,j) in pairs
        println("$i $j")
    end
end

try
    main()
catch e
    println(stderr, sprint(showerror, e))
    exit(1)
end
