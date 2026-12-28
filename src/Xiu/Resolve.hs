{-# LANGUAGE OverloadedStrings   #-}
{-# LANGUAGE RecordWildCards     #-}
{-# LANGUAGE ScopedTypeVariables #-}

import           Data.Aeson (ToJSON (..), object, (.=))
import           Data.Text  (Text)

data ResolvedProject = ResolvedProject
    { resName       :: Text
    , resLocation   :: Text
    , resEditor     :: Text
    , resHookScript :: Text
    } deriving (Show, Eq)

instance ToJSON ResolvedProject where
    toJSON ResolvedProject{..} = object
        [ "name"        .= resName
        , "location"    .= resLocation
        , "editor"      .= resEditor
        , "hook_script" .=resHookScript]

data OutputFormat
    = FormatJson
    | FormatPosix
    | FormatFish
    deriving (Show, Eq)
