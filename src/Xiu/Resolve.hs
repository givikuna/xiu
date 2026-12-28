{-# LANGUAGE OverloadedStrings   #-}
{-# LANGUAGE RecordWildCards     #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Xiu.Resolve
    ( ResolvedProject (..)
    , OutputFormat (..)
    , parseOutputFormat
    , resolveProject
    , resolveEditorCommand
    , formatResolved
    , shellQuotePosix
    , shellQuoteFish
    ) where

import           Data.Aeson           (ToJSON (..), encode, object, (.=))
import qualified Data.ByteString.Lazy as BL
import qualified Data.Map.Strict      as Map
import           Data.Maybe           (fromMaybe)
import           Data.Text            (Text)
import qualified Data.Text            as T
import qualified Data.Text.Encoding   as TE
import           Xiu.Config

data ResolvedProject = ResolvedProject
    { resName       :: Text
    , resLocation   :: Text
    , resEditor     :: Text  -- Empty string "" when disabled or unset
    , resHookScript :: Text  -- Empty string "" when unset
    } deriving (Show, Eq)

instance ToJSON ResolvedProject where
    toJSON ResolvedProject{..} = object
        [ "name"        .= resName
        , "location"    .= resLocation
        , "editor"      .= resEditor
        , "hook_script" .= resHookScript
        ]

data OutputFormat
    = FormatJson
    | FormatPosix
    | FormatFish
    deriving (Show, Eq)

parseOutputFormat :: Text -> Either String OutputFormat
parseOutputFormat raw =
    case T.toLower raw of
        "json"  -> Right FormatJson
        "posix" -> Right FormatPosix
        "fish"  -> Right FormatFish
        other   -> Left ("unknown output format: " <> T.unpack other <> " (expected json, posix, or fish)")

resolveProject :: XiuConfig -> Text -> IO (Either Text ResolvedProject)
resolveProject cfg projName =
    case Map.lookup projName (xcProjects cfg) of
        Nothing ->
            pure $ Left ("unknown project: '" <> projName <> "'. run `xiu list` to see configured projects")
        Just ProjectConfig{..} -> do
            expandedDir <- expandPath (T.unpack projLocation)
            let (effectiveEditor :: Text) = resolveEditorCommand projEditor (gcDefaultEditor (xcConfig cfg))
                (hook :: Text)            = fromMaybe "" projHookScript
            pure $ Right ResolvedProject
                { resName       = projName
                , resLocation   = T.pack expandedDir
                , resEditor     = effectiveEditor
                , resHookScript = hook
                }

resolveEditorCommand :: EditorSetting -> EditorSetting -> Text
resolveEditorCommand projSetting defaultSetting =
    case projSetting of
        EditorDisabled    -> ""
        EditorCommand cmd -> normalizeEditor cmd
        EditorInherit     ->
            case defaultSetting of
                EditorCommand cmd -> normalizeEditor cmd
                EditorDisabled    -> ""
                EditorInherit     -> ""

normalizeEditor :: Text -> Text
normalizeEditor raw =
    let (trimmed :: Text) = T.strip raw
    in if T.null trimmed
        then ""
        else if T.any (== ' ') trimmed
            then trimmed
            else case T.toLower trimmed of
                "vscode"   -> "code ."
                "vscodium" -> "codium ."
                "helix"    -> "hx ."
                _          -> trimmed <> " ."

formatResolved :: OutputFormat -> ResolvedProject -> Text
formatResolved FormatJson res =
    (TE.decodeUtf8 . BL.toStrict . encode) res
formatResolved FormatPosix ResolvedProject{..} =
    T.unlines
        [ "_xiu_dir="    <> shellQuotePosix resLocation
        , "_xiu_editor=" <> shellQuotePosix resEditor
        , "_xiu_hook="   <> shellQuotePosix resHookScript
        ]
formatResolved FormatFish ResolvedProject{..} =
    T.unlines
        [ "set -l _xiu_dir "    <> shellQuoteFish resLocation
        , "set -l _xiu_editor " <> shellQuoteFish resEditor
        , "set -l _xiu_hook "   <> shellQuoteFish resHookScript
        ]

shellQuotePosix :: Text -> Text
shellQuotePosix t = "'" <> T.replace "'" "'\\''" t <> "'"

shellQuoteFish :: Text -> Text
shellQuoteFish t =
    "'" <> T.replace "'" "\\'" (T.replace "\\" "\\\\" t) <> "'"
