{-# LANGUAGE OverloadedStrings   #-}
{-# LANGUAGE RecordWildCards     #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Main (main) where

import qualified Data.Map.Strict     as Map
import           Data.Text           (Text)
import qualified Data.Text           as T
import qualified Data.Text.IO        as TIO
import           Options.Applicative
import           System.Exit         (exitFailure)
import           System.IO           (stderr)
import           Xiu.Config
import           Xiu.Resolve
import           Xiu.Shells

data Command
    = CmdInit Shell Text
    | CmdResolve OutputFormat Text
    | CmdList
    | CmdDirectJump Text
    deriving (Show, Eq)

commandParser :: Parser Command
commandParser =
    hsubparser
        ( command "init"
            (info initParser (progDesc "print shell integration code (bash, zsh, fish, nushell, elvish)"))
       <> command "list"
            (info (pure CmdList) (progDesc "list all configured projects"))
       <> command "__resolve"
            (info resolveParser (progDesc "internal: resolve a project for shell wrappers"))
        )
    <|> (CmdDirectJump <$> strArgument (metavar "PROJECT" <> help "Project ID to jump to"))

initParser :: Parser Command
initParser =
    CmdInit
        <$> argument (eitherReader (parseShell . T.pack))
                (metavar "SHELL" <> help "target shell: bash | zsh | fish | nushell | elvish")
        <*> strOption
                ( long "bin"
               <> metavar "PATH"
               <> value "xiu"
               <> help "path to the xiu binary embedded in the generated shell script"
                )

resolveParser :: Parser Command
resolveParser =
    CmdResolve
        <$> argument (eitherReader (parseOutputFormat . T.pack))
                (metavar "FORMAT" <> help "output format: json | posix | fish")
        <*> strArgument
                (metavar "PROJECT" <> help "project name to resolve")

cliInfo :: ParserInfo Command
cliInfo = info (commandParser <**> helper)
    ( fullDesc
   <> progDesc "declarative project switcher with direnv/devenv and editor integration"
   <> header "xiu - jump straight into your projects"
    )

main :: IO ()
main = execParser cliInfo >>= \cmd -> runCommand cmd

runCommand :: Command -> IO ()
runCommand (CmdInit sh binPath) =
    TIO.putStr (generateInit sh binPath)
runCommand (CmdResolve fmt projName) = do
    (cfg :: XiuConfig) <- loadConfigOrDie
    (res :: Either Text ResolvedProject) <- resolveProject cfg projName
    case res of
        Left err       -> dieWith err
        Right resolved -> TIO.putStrLn (formatResolved fmt resolved)
runCommand CmdList = do
    cfg :: XiuConfig <- loadConfigOrDie
    let defEd = gcDefaultEditor (xcConfig cfg)
        rows  = Map.toList (xcProjects cfg)
    if null rows
        then TIO.putStrLn "No projects configured."
        else mapM_ (printRow defEd) rows
  where
    printRow :: EditorSetting -> (Text, ProjectConfig) -> IO ()
    printRow defEd (name, ProjectConfig{..}) = do
        let (ed :: Text)       = resolveEditorCommand projEditor defEd
            (edNote :: Text)   = if T.null ed then "(no editor)" else "[" <> ed <> "]"
            (hookNote :: Text) = case projHookScript of
                Nothing -> ""
                Just h  -> " {hook: " <> h <> "}"
        TIO.putStrLn (name <> " -> " <> projLocation <> " " <> edNote <> hookNote)
runCommand (CmdDirectJump projName) =
    dieWith $ T.unlines
        [ "cannot `cd` your parent shell directly into '" <> projName <> "' from a subprocess."
        , "enable shell integration first, e.g.:"
        , "  bash:    eval \"$(xiu init bash)\""
        , "  zsh:     eval \"$(xiu init zsh)\""
        , "  fish:    xiu init fish | source"
        , "  nushell: xiu init nushell | save -f ~/.config/nushell/xiu.nu; source ~/.config/nushell/xiu.nu"
        , "  elvish:  eval (xiu init elvish | slurp)"
        ]

loadConfigOrDie :: IO XiuConfig
loadConfigOrDie = loadConfig >>= \eCfg ->
    case eCfg of
        Left err  -> dieWith (T.pack err)
        Right cfg -> pure cfg

dieWith :: Text -> IO a
dieWith msg = do
    TIO.hPutStrLn stderr ("xiu: " <> msg)
    exitFailure
