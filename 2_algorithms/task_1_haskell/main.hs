import Data.Bits
import Data.List (nub)
import Text.Read (readMaybe)

type Mask = Int

parseInput :: String -> Maybe (Int, [Mask])
parseInput input = do
  rows <- mapM (mapM readMaybe . words) (lines input)
  case rows of
    [n,m]:sets | n >= 1 && n <= 18 && m >= 0 && m <= 22 && length sets == m -> do
      masks <- mapM (parseSet n) sets
      return (n,masks)
    _ -> Nothing
  where
    parseSet n (size:xs)
      | size >= 0 && size <= n && length xs == size && length (nub xs) == size
        && all (\x -> x >= 1 && x <= n) xs = Just (foldl setBit 0 (map (subtract 1) xs))
    parseSet _ _ = Nothing

better :: [Int] -> Maybe [Int] -> Maybe [Int]
better xs Nothing = Just xs
better xs old@(Just ys)
  | (length xs,xs) < (length ys,ys) = Just xs
  | otherwise = old

solve :: Int -> [Mask] -> Maybe [Int]
solve n sets = search 1 sets suffixes 0 [] Nothing
  where
    full = bit n - 1
    suffixes = scanr (.|.) 0 sets
    search _ _ _ covered selected best | covered == full = better (reverse selected) best
    search _ [] _ _ _ best = best
    search i (s:ss) (remaining:rs) covered selected best
      | covered .|. remaining /= full = best
      | maybe False (\b -> length selected >= length b) best = best
      | otherwise =
          let with = search (i+1) ss rs (covered .|. s) (i:selected) best
          in search (i+1) ss rs covered selected with
    search _ _ _ _ _ best = best

main :: IO ()
main = do
  input <- getContents
  case parseInput input of
    Nothing -> putStrLn "INVALID"
    Just (n,sets) -> case solve n sets of
      Nothing -> putStrLn "NO COVER"
      Just selected -> do
        print (length selected)
        putStrLn (unwords (map show selected))
