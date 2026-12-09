import Foundation

enum ConversionError: Error, CustomStringConvertible {
    case invalid(String)
    var description: String {
        switch self { case .invalid(let message): return message }
    }
}

func convert(_ input: String, _ output: String) throws {
    let source = URL(fileURLWithPath: input).standardizedFileURL.resolvingSymlinksInPath()
    let destination = URL(fileURLWithPath: output).standardizedFileURL.resolvingSymlinksInPath()
    guard source != destination else { throw ConversionError.invalid("Вход и выход должны различаться") }
    let reader = try FileHandle(forReadingFrom: source)
    defer { try? reader.close() }
    let header = [UInt8](try reader.read(upToCount: 8) ?? Data())
    guard header.count == 8 else { throw ConversionError.invalid("Неполный заголовок") }
    guard Array(header[0..<4]) == Array("ADC1".utf8) else {
        throw ConversionError.invalid("Неверная метка ADC1")
    }
    let count = (0..<4).reduce(UInt32(0)) { $0 | UInt32(header[4 + $1]) << (8 * $1) }
    guard count <= 1_000_000 else { throw ConversionError.invalid("Количество вне диапазона") }
    let expected = 8 + (UInt64(count) * 12 + 7) / 8
    guard try reader.seekToEnd() == expected else { throw ConversionError.invalid("Неверная длина файла") }
    try reader.seek(toOffset: 8)

    // The temporary file is in the destination directory: errors never publish partial TSV.
    let temporary = destination.deletingLastPathComponent().appendingPathComponent(".adc-\(UUID().uuidString).tmp")
    guard FileManager.default.createFile(atPath: temporary.path, contents: nil) else {
        throw ConversionError.invalid("Не удалось создать временный файл")
    }
    defer { try? FileManager.default.removeItem(at: temporary) }
    let writer = try FileHandle(forWritingTo: temporary)
    defer { try? writer.close() }
    try writer.write(contentsOf: Data("index\tvalue\n".utf8))
    var pending = [UInt8]()
    var index = 1
    while let chunk = try reader.read(upToCount: 65536), !chunk.isEmpty {
        pending.append(contentsOf: chunk)
        var position = 0
        var text = ""
        while index + 1 <= Int(count) && position + 3 <= pending.count {
            let x = Int(pending[position]) + 256 * Int(pending[position + 1] & 15)
            let y = Int(pending[position + 1] >> 4) + 16 * Int(pending[position + 2])
            text += "\(index)\t\(x)\n\(index + 1)\t\(y)\n"
            index += 2
            position += 3
        }
        pending = Array(pending.dropFirst(position))
        try writer.write(contentsOf: Data(text.utf8))
    }
    if index <= Int(count) {
        guard pending.count == 2, pending[1] & 240 == 0 else {
            throw ConversionError.invalid("Неверные биты заполнения")
        }
        let value = Int(pending[0]) + 256 * Int(pending[1])
        try writer.write(contentsOf: Data("\(index)\t\(value)\n".utf8))
        pending.removeAll()
        index += 1
    }
    guard pending.isEmpty, index == Int(count) + 1 else {
        throw ConversionError.invalid("Неполная группа измерений")
    }
    try writer.synchronize()
    try writer.close()
    // POSIX rename atomically replaces an existing destination on the same filesystem.
    guard rename(temporary.path, destination.path) == 0 else {
        throw ConversionError.invalid("Не удалось сохранить результат: \(String(cString: strerror(errno)))")
    }
    print(count)
}

do {
    guard CommandLine.arguments.count == 3 else {
        throw ConversionError.invalid("Запуск: swift main.swift input.adc output.tsv")
    }
    try convert(CommandLine.arguments[1], CommandLine.arguments[2])
} catch {
    FileHandle.standardError.write(Data("Ошибка: \(error)\n".utf8))
    exit(1)
}
