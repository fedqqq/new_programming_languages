(require '[clojure.java.io :as io] '[clojure.string :as str])
(import '[java.nio.file Files StandardCopyOption CopyOption]
        '[java.nio.charset StandardCharsets CodingErrorAction]
        '[java.io BufferedReader InputStreamReader])

(defn invalid [line column reason]
  (throw (ex-info (str "Строка " line ", столбец " column ": " reason) {})))
(defn fields [text]
  (if (str/blank? text) [] (str/split (str/trim text) #"\s+")))
(defn integer [s line column low high]
  (let [n (try
            (when-not (re-matches #"[+-]?[0-9]+" s) (invalid line column "неверное целое число"))
            (Long/parseLong s)
            (catch NumberFormatException _ (invalid line column "слишком большое число")))]
    (when-not (<= low n high) (invalid line column "значение вне диапазона"))
    n))

(defn read-matrix [path]
  (let [decoder (doto (.newDecoder StandardCharsets/UTF_8)
                  (.onMalformedInput CodingErrorAction/REPORT)
                  (.onUnmappableCharacter CodingErrorAction/REPORT))]
    (with-open [reader (BufferedReader. (InputStreamReader. (io/input-stream path) decoder))]
      (let [header (fields (or (.readLine reader) ""))]
        (when-not (= 1 (count header)) (invalid 1 1 "ожидается размер n"))
        (let [n (integer (first header) 1 1 1 1000)
              matrix (mapv (fn [i]
                             (let [row (fields (or (.readLine reader) ""))]
                               (when-not (= n (count row))
                                 (invalid (+ i 2) (inc (min n (count row))) "неверное число столбцов"))
                               (mapv (fn [j x] (integer x (+ i 2) (inc j) 0 1000000)) (range n) row)))
                           (range n))]
          (when (.readLine reader) (invalid (+ n 2) 1 "лишняя строка"))
          matrix)))))

(defn convert [input output]
  (let [source (.getCanonicalFile (io/file input))
        destination (.getCanonicalFile (io/file output))]
    (when (or (= source destination)
              (and (.exists destination) (Files/isSameFile (.toPath source) (.toPath destination))))
      (throw (ex-info "Вход и выход должны различаться" {})))
    (let [matrix (read-matrix source)
          n (count matrix)
          temporary (Files/createTempFile (.toPath (.getParentFile destination)) ".dot-" ".tmp"
                                          (make-array java.nio.file.attribute.FileAttribute 0))]
      (try
        (with-open [writer (io/writer (.toFile temporary) :encoding "UTF-8")]
          (.write writer "digraph G {\n")
          (doseq [i (range n)] (.write writer (str "  v" i ";\n")))
          (doseq [i (range n) j (range n) :let [weight (get-in matrix [i j])] :when (pos? weight)]
            (.write writer (str "  v" i " -> v" j " [label=\"" weight "\"];\n")))
          (.write writer "}\n"))
        (Files/move temporary (.toPath destination)
                    (into-array CopyOption [StandardCopyOption/REPLACE_EXISTING StandardCopyOption/ATOMIC_MOVE]))
        (finally (Files/deleteIfExists temporary))))))

(try
  (when-not (= 2 (count *command-line-args*))
    (throw (ex-info "Запуск: clojure main.clj matrix.txt graph.dot" {})))
  (apply convert *command-line-args*)
  (catch Exception e
    (binding [*out* *err*] (println (.getMessage e)))
    (System/exit 1)))
