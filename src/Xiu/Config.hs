{-# LANGUAGE OverloadedStrings   #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Xiu.Config
    ( EditorSetting (..)
    , ProjectConfig (..)
    , GlobalConfig (..)
    , XiuConfig (..)
    , loadConfig
    , parseConfigBytes
    , expandPath
    ) where

import           Data.Aeson
    (FromJSON (..), Value (..), eitherDecode, withObject, (.!=), (.:), (.:?))
import qualified Data.ByteString.Lazy as BL
import           Data.Char            (isAlphaNum)
import           Data.Map.Strict      (Map)
import qualified Data.Map.Strict      as Map
import           Data.Maybe           (fromMaybe)
import           Data.Text            (Text)
import           System.Directory
    (XdgDirectory (..), doesFileExist, getHomeDirectory, getXdgDirectory)
import           System.Environment   (lookupEnv)
import           System.FilePath      ((</>))

data EditorSetting
    = EditorCommand Text
    | EditorDisabled
    | EditorInherit
    deriving (Show, Eq)

instance FromJSON EditorSetting where
    parseJSON (String s)   = pure (EditorCommand s)
    parseJSON (Bool False) = pure EditorDisabled
    parseJSON Null         = pure EditorInherit
    parseJSON _            = fail "editor must be a string, false, or null"

data ProjectConfig = ProjectConfig
    { projLocation   :: Text
    , projEditor     :: EditorSetting
    , projHookScript :: Maybe Text
    } deriving (Show, Eq)

instance FromJSON ProjectConfig where
    parseJSON = withObject "ProjectConfig" $ \obj -> do
            (loc :: Text) <- obj .: "location"
            (ed :: EditorSetting) <- obj .:? "editor" .!= EditorInherit
            (hook :: Maybe Text) <- obj .:? "hook-script"
            pure ProjectConfig
                { projLocation = loc
                , projEditor = ed
                , projHookScript = hook}

data GlobalConfig = GlobalConfig
    { gcDefaultEditor :: EditorSetting
    } deriving (Show, Eq)

instance FromJSON GlobalConfig where
    parseJSON = withObject "GlobalConfig" $ \obj -> do
        (defEd :: EditorSetting) <- obj .:? "default-editor" .!= EditorInherit
        pure GlobalConfig { gcDefaultEditor = defEd }

data XiuConfig = XiuConfig
    { xcProjects :: Map Text ProjectConfig
    , xcConfig   :: GlobalConfig
    } deriving (Show, Eq)

instance FromJSON XiuConfig where
    parseJSON = withObject "XiuConfig" $ \obj -> do
        (projs :: Map Text ProjectConfig) <- obj .:? "projects" .!= Map.empty
        (cfg :: GlobalConfig) <- obj .:? "config" .!= GlobalConfig EditorInherit
        pure XiuConfig
            { xcProjects = projs
            , xcConfig   = cfg
            }

parseConfigBytes :: BL.ByteString -> Either String XiuConfig
parseConfigBytes = eitherDecode

loadConfig :: IO (Either String XiuConfig)
loadConfig = do
    (mPath :: Maybe FilePath) <- findConfigPath
    case mPath of
        Nothing ->
            pure $ Left
                "couldn't find xiu config.json"
        Just path -> do
            exists <- doesFileExist path
            if not exists
                then pure $ Left ("config file does not exist: " <> path)
                else do
                    (raw :: BL.ByteString) <- BL.readFile path
                    case parseConfigBytes raw of
                        Left err  -> pure $ Left ("failed to parse " <> path <> ": " <> err)
                        Right cfg -> pure $ Right cfg

findConfigPath :: IO (Maybe FilePath)
findConfigPath = do
    mEnv <- lookupEnv "XIU_CONFIG"
    case mEnv of
        Just p | not (null p) -> pure (Just p)
        _ -> do
            (xdgPath :: FilePath) <- getXdgDirectory XdgConfig ("xiu" </> "config.json")
            (xdgExists :: Bool) <- doesFileExist xdgPath
            if xdgExists
                then pure (Just xdgPath)
                else do
                    let etcPath :: FilePath = "/etc/xiu/config.json"
                    doesFileExist etcPath >>=
                        \(etcExists :: Bool) -> pure (if etcExists then Just etcPath else Nothing)

expandPath :: FilePath -> IO FilePath
expandPath rawPath = do
    (withHome :: FilePath) <- expandTilde rawPath
    expandEnvVars withHome

expandTilde :: FilePath -> IO FilePath
expandTilde "~" = getHomeDirectory
expandTilde ('~' : '/' : rest) = do
    (home :: FilePath) <- getHomeDirectory
    pure (home </> rest)
expandTilde other = pure other

expandEnvVars :: String -> IO String
expandEnvVars [] = pure []
expandEnvVars ('$' : '{' : rest) =
    case break (== '}') rest of
        (varName, '}' : after) -> do
            (mVal :: Maybe String) <- lookupEnv varName
            (tailExpanded :: String) <- expandEnvVars after
            pure (fromMaybe ("${" <> varName <> "}") mVal <> tailExpanded)
        _ -> ('$' :) <$> expandEnvVars ('{' : rest)
expandEnvVars ('$' : rest) =
    let (varName, after) :: ([Char], [Char]) = span isEnvChar rest
    in if null varName
        then ('$' :) <$> expandEnvVars rest
        else do
            lookupEnv varName >>=
                \(mVal :: Maybe String) -> (expandEnvVars after) >>=
                    \(tailExpanded :: String)
                        -> pure (fromMaybe ('$' : varName) mVal <> tailExpanded)
expandEnvVars (c : cs) = (c :) <$> expandEnvVars cs

isEnvChar :: Char -> Bool
isEnvChar c = isAlphaNum c || c == '_'
