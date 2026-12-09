import std/strutils

proc read32(file: File): uint32 =
  var bytes: array[4, uint8]
  if file.readBuffer(addr bytes[0], 4) != 4:
    raise newException(IOError, "Truncated file")
  for i in 0..3: result = result or (uint32(bytes[i]) shl (8*i))

proc write32(file: File, value: uint32) =
  var bytes: array[4, uint8]
  for i in 0..3: bytes[i] = uint8((value shr (8*i)) and 255)
  if file.writeBuffer(addr bytes[0], 4) != 4:
    raise newException(IOError, "Write error")
  file.flushFile()

proc main() =
  let path = stdin.readLine()
  let file = open(path, fmReadWriteExisting)
  defer: file.close()
  var magic: array[4, char]
  if file.readBuffer(addr magic[0], 4) != 4 or magic != ['M','S','R','1']:
    raise newException(ValueError, "Invalid MSR1 header")
  let count = read32(file)
  if count > 1000000 or file.getFileSize() != 8'i64 + 4'i64 * int64(count):
    raise newException(ValueError, "Invalid file size or count")
  var line: string
  while stdin.readLine(line):
    let tokens = line.splitWhitespace()
    if tokens == @["QUIT"]: break
    if tokens == @["COUNT"]:
      echo count
      continue
    try:
      if tokens.len == 0: raise newException(ValueError, "command")
      if (tokens[0] == "GET" and tokens.len == 2) or (tokens[0] == "SET" and tokens.len == 3):
        let index = parseBiggestInt(tokens[1])
        if index < 1 or index > int64(count): raise newException(ValueError, "index")
        var value: int64
        if tokens[0] == "SET":
          value = parseBiggestInt(tokens[2])
          if value < int64(low(int32)) or value > int64(high(int32)):
            raise newException(ValueError, "value")
        file.setFilePos(8'i64 + 4'i64 * (index-1))
        if tokens[0] == "GET": echo cast[int32](read32(file))
        else:
          write32(file, cast[uint32](int32(value)))
          echo "OK"
      else: echo "ERR"
    except ValueError: echo "ERR"

try: main()
except CatchableError as e:
  stderr.writeLine(e.msg)
  quit(1)
