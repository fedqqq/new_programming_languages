open System
open System.IO
open System.Text
open System.Globalization
open System.Collections.Generic

let invalid line reason = failwithf "Строка %d: %s" line reason
let tokens (line: string) = line.Split([|' '; '\t'; '\r'|], StringSplitOptions.RemoveEmptyEntries)
let integer line (s: string) =
    match Int64.TryParse(s, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture) with
    | true, value -> value
    | _ -> invalid line "неверное целое число"

let convert input output =
    let inputPath, outputPath = Path.GetFullPath(input), Path.GetFullPath(output)
    if inputPath = outputPath then failwith "Вход и выход должны различаться"
    use reader = new StreamReader(inputPath, UTF8Encoding(false, true), false)
    let read line =
        match reader.ReadLine() with
        | null -> invalid line "неожиданный конец файла"
        | text -> tokens text
    let header = read 1
    if header.Length <> 3 then invalid 1 "ожидаются rows cols entries"
    let rows, cols, entries = integer 1 header.[0], integer 1 header.[1], integer 1 header.[2]
    if rows < 1L || rows > 10000L || cols < 1L || cols > 10000L || entries < 0L || entries > 100000L then
        invalid 1 "размеры вне диапазона"
    let values = Dictionary<int * int, int64>()
    for i in 0 .. int entries - 1 do
        let line = i + 2
        let fields = read line
        if fields.Length <> 3 then invalid line "ожидаются row col value"
        let r, c, v = integer line fields.[0], integer line fields.[1], integer line fields.[2]
        if r < 0L || r >= rows || c < 0L || c >= cols then invalid line "индекс вне матрицы"
        if v < -1000000L || v > 1000000L then invalid line "значение вне диапазона"
        let key = int r, int c
        let previous = match values.TryGetValue(key) with true, old -> old | _ -> 0L
        values.[key] <- previous + v
    if reader.ReadLine() <> null then invalid (int entries + 2) "лишняя строка"
    let nonzero =
        values
        |> Seq.filter (fun pair -> pair.Value <> 0L)
        |> Seq.sortBy (fun pair -> pair.Key)
        |> Seq.toArray
    let rowPtr = Array.zeroCreate<int> (int rows + 1)
    for pair in nonzero do
        let r, _ = pair.Key
        rowPtr.[r+1] <- rowPtr.[r+1] + 1
    for r in 1 .. int rows do rowPtr.[r] <- rowPtr.[r] + rowPtr.[r-1]
    let join numbers = numbers |> Seq.map (fun x -> string x) |> String.concat " "
    let temporary = Path.Combine(Path.GetDirectoryName(outputPath), ".csr-" + Guid.NewGuid().ToString("N"))
    try
        use writer = new StreamWriter(temporary, false, UTF8Encoding(false))
        writer.NewLine <- "\n"
        writer.WriteLine(sprintf "%d %d %d" rows cols nonzero.Length)
        writer.WriteLine(join rowPtr)
        writer.WriteLine(nonzero |> Seq.map (fun pair -> snd pair.Key) |> join)
        writer.WriteLine(nonzero |> Seq.map (fun pair -> pair.Value) |> join)
        writer.Flush()
        writer.Close()
        File.Move(temporary, outputPath, true)
    finally
        if File.Exists(temporary) then File.Delete(temporary)
    printfn "%d" nonzero.Length

try
    let args = fsi.CommandLineArgs |> Array.skip 1
    if args.Length <> 2 then failwith "Запуск: dotnet fsi main.fsx input.coo output.csr"
    convert args.[0] args.[1]
with e -> eprintfn "%s" e.Message; exit 1
