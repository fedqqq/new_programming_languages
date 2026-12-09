object Main {
  def main(args: Array[String]): Unit = {
    try {
      val tokens = scala.io.Source.stdin.mkString.split("\\s+").filter(_.nonEmpty)
      require(tokens.nonEmpty, "INVALID")
      val n = tokens(0).toInt
      require(n >= 1 && n <= 100000 && tokens.length == n + 1, "INVALID")
      val h = tokens.drop(1).map(_.toLong)
      require(h.forall(x => x >= 1 && x <= 1000000000L), "INVALID")
      val stack = new Array[Int](n)
      var top = 0
      var best = 0L
      var bestLeft = 0
      var bestRight = 0
      for (i <- 0 to n) {
        val current = if (i == n) 0L else h(i)
        while (top > 0 && h(stack(top - 1)) >= current) {
          top -= 1
          val height = h(stack(top))
          val left = if (top == 0) 0 else stack(top - 1) + 1
          val right = i - 1
          val area = height * (right - left + 1).toLong
          if (area > best || (area == best && (left < bestLeft || (left == bestLeft && right < bestRight)))) {
            best = area; bestLeft = left; bestRight = right
          }
        }
        if (i < n) { stack(top) = i; top += 1 }
      }
      println(s"$best ${bestLeft + 1} ${bestRight + 1}")
    } catch {
      case _: Exception => System.err.println("INVALID"); sys.exit(1)
    }
  }
}
