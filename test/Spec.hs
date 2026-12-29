{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import           Control.Monad        (unless)
import qualified Data.ByteString.Lazy as BL
import qualified Data.Text            as T
import           System.Exit          (exitFailure)
import           Xiu.Config
import           Xiu.Resolve
import           Xiu.Shells

sampleJson :: BL.ByteString
sampleJson =
    "{\
    \  \"projects\": {\
    \    \"alpha\": { \"location\": \"/tmp/alpha\", \"editor\": \"nvim\" },\
    \    \"beta\":  { \"location\": \"/tmp/beta\",  \"editor\": false, \"hook-script\": \"docker compose up -d\" },\
    \    \"gamma\": { \"location\": \"/tmp/gamma\" }\
    \  },\
    \  \"config\": { \"default-editor\": \"vscode\" }\
    \}"

assertEq :: (Eq a, Show a) => String -> a -> a -> IO ()
assertEq label expected actual =
    unless (expected == actual) $ do
        putStrLn ("FAIL [" <> label <> "]: expected " <> show expected <> ", got " <> show actual)
        exitFailure

main :: IO ()
main = do
    cfg <- case parseConfigBytes sampleJson of
        Left err -> putStrLn ("JSON parse failed: " <> err) >> exitFailure
        Right c  -> pure c

    Right alpha <- resolveProject cfg "alpha"
    assertEq "alpha editor override" "nvim ." (resEditor alpha)

    Right beta <- resolveProject cfg "beta"
    assertEq "beta editor disabled" "" (resEditor beta)
    assertEq "beta hook script" "docker compose up -d" (resHookScript beta)

    Right gamma <- resolveProject cfg "gamma"
    assertEq "gamma inherits default-editor" "code ." (resEditor gamma)

    assertEq "POSIX quoting" "'it'\\''s ok'" (shellQuotePosix "it's ok")
    assertEq "Fish quoting"  "'it\\'s \\\\ok'" (shellQuoteFish "it's \\ok")

    mapM_ (\sh -> do
        let out = generateInit sh "/usr/bin/xiu"
        assertEq ("init " <> show sh <> " non-empty") False (T.null (T.strip out))
        ) allShells

    putStrLn "all Haskell unit tests passed."
