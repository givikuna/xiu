{-# LANGUAGE OverloadedStrings   #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Xiu.Shells
    ( Shell (..)
    , allShells
    , parseShell
    , generateInit
    ) where

import           Data.Aeson           (encode)
import qualified Data.ByteString.Lazy as BL
import           Data.Text            (Text)
import qualified Data.Text            as T
import qualified Data.Text.Encoding   as TE
import           Xiu.Resolve          (shellQuoteFish, shellQuotePosix)

data Shell
    = Bash
    | Zsh
    | Fish
    | Nushell
    | Elvish
    deriving (Show, Eq, Enum, Bounded)

allShells :: [Shell]
allShells = [minBound .. maxBound]

parseShell :: Text -> Either String Shell
parseShell raw =
    case T.toLower raw of
        "bash"    -> Right Bash
        "zsh"     -> Right Zsh
        "fish"    -> Right Fish
        "nushell" -> Right Nushell
        "nu"      -> Right Nushell
        "elvish"  -> Right Elvish
        other     -> Left ("unsupported shell: " <> T.unpack other <> " (expected bash, zsh, fish, nushell, or elvish)")

generateInit :: Shell -> Text -> Text
generateInit Bash    bin = posixInit "bash" bin
generateInit Zsh     bin = posixInit "zsh"  bin
generateInit Fish    bin = fishInit bin
generateInit Nushell bin = nushellInit bin
generateInit Elvish  bin = elvishInit bin

posixInit :: Text -> Text -> Text
posixInit shellName bin =
    let (qBin :: Text) = shellQuotePosix bin
    in T.unlines
        [ "xiu() {"
        , "  if [ \"$#\" -ne 1 ] || [ \"${1#-}\" != \"$1\" ] || [ \"$1\" = \"list\" ] || [ \"$1\" = \"init\" ] || [ \"$1\" = \"__resolve\" ]; then"
        , "    " <> qBin <> " \"$@\""
        , "    return $?"
        , "  fi"
        , ""
        , "  local _xiu_out _xiu_dir _xiu_editor _xiu_hook"
        , "  _xiu_out=\"$(" <> qBin <> " __resolve posix \"$1\")\" || return $?"
        , "  eval \"$_xiu_out\""
        , ""
        , "  cd \"$_xiu_dir\" || return $?"
        , ""
        , "  # Wait synchronously for direnv (including `use devenv` / `use flake` inside .envrc)"
        , "  if [ -f \".envrc\" ] && command -v direnv >/dev/null 2>&1; then"
        , "    eval \"$(direnv export " <> shellName <> ")\""
        , "  # Fallback: if no .envrc, wait synchronously for standalone devenv.nix"
        , "  elif [ -f \"devenv.nix\" ] && command -v devenv >/dev/null 2>&1; then"
        , "    eval \"$(devenv print-dev-env)\""
        , "  fi"
        , ""
        , "  if [ -n \"$_xiu_hook\" ]; then"
        , "    sh -c \"$_xiu_hook\" || return $?"
        , "  fi"
        , ""
        , "  if [ -n \"$_xiu_editor\" ]; then"
        , "    sh -c \"$_xiu_editor\""
        , "  fi"
        , "}"
        ]

fishInit :: Text -> Text
fishInit bin =
    let (qBin :: Text) = shellQuoteFish bin
    in T.unlines
        [ "function xiu"
        , "  if test (count $argv) -ne 1"
        , "    " <> qBin <> " $argv"
        , "    return $status"
        , "  end"
        , "  switch $argv[1]"
        , "    case '-*' list init __resolve"
        , "      " <> qBin <> " $argv"
        , "      return $status"
        , "  end"
        , ""
        , "  set -l _xiu_out (" <> qBin <> " __resolve fish $argv[1] | string collect)"
        , "  or return $status"
        , "  eval $_xiu_out"
        , ""
        , "  cd $_xiu_dir"
        , "  or return $status"
        , ""
        , "  if test -f .envrc; and type -q direnv"
        , "    direnv export fish | source"
        , "  else if test -f devenv.nix; and type -q devenv"
        , "    if test -n \"$_xiu_hook\""
        , "      devenv shell -- sh -c \"$_xiu_hook\""
        , "      or return $status"
        , "    end"
        , "    if test -n \"$_xiu_editor\""
        , "      devenv shell -- sh -c \"$_xiu_editor\""
        , "    end"
        , "    return $status"
        , "  end"
        , ""
        , "  if test -n \"$_xiu_hook\""
        , "    sh -c \"$_xiu_hook\""
        , "    or return $status"
        , "  end"
        , ""
        , "  if test -n \"$_xiu_editor\""
        , "    sh -c \"$_xiu_editor\""
        , "  end"
        , "end"
        ]

nushellInit :: Text -> Text
nushellInit bin =
    let (qBin :: Text) = (TE.decodeUtf8 . BL.toStrict . encode) bin
    in T.unlines
        [ "def --env xiu [...args: string] {"
        , "  let bin = " <> qBin
        , "  if ($args | length) != 1 {"
        , "    ^$bin ...$args"
        , "    return"
        , "  }"
        , "  let target = ($args | first)"
        , "  if ($target | str starts-with \"-\") or ($target in [\"list\", \"init\", \"__resolve\"]) {"
        , "    ^$bin ...$args"
        , "    return"
        , "  }"
        , ""
        , "  let resolved = (^$bin __resolve json $target | from json)"
        , "  cd $resolved.location"
        , ""
        , "  if (\".envrc\" | path exists) and (which direnv | is-not-empty) {"
        , "    let raw_env = (^direnv export json | str trim)"
        , "    if ($raw_env | is-not-empty) {"
        , "      let pairs = ($raw_env | from json | transpose k v)"
        , "      let to_set = ($pairs | where {|r| $r.v != null })"
        , "      if ($to_set | is-not-empty) {"
        , "        $to_set | transpose -r -d | load-env"
        , "      }"
        , "      for row in ($pairs | where {|r| $r.v == null }) {"
        , "        hide-env -i $row.k"
        , "      }"
        , "    }"
        , "  } else if (\"devenv.nix\" | path exists) and (which devenv | is-not-empty) {"
        , "    if ($resolved.hook_script | is-not-empty) {"
        , "      ^devenv shell -- sh -c $resolved.hook_script"
        , "    }"
        , "    if ($resolved.editor | is-not-empty) {"
        , "      ^devenv shell -- sh -c $resolved.editor"
        , "    }"
        , "    return"
        , "  }"
        , ""
        , "  if ($resolved.hook_script | is-not-empty) {"
        , "    ^sh -c $resolved.hook_script"
        , "  }"
        , "  if ($resolved.editor | is-not-empty) {"
        , "    ^sh -c $resolved.editor"
        , "  }"
        , "}"
        ]

-- this might frankly not work :(
elvishInit :: Text -> Text
elvishInit bin =
    let (qBin :: Text) = "'" <> T.replace "'" "''" bin <> "'"
    in T.unlines
        [ "use os"
        , "use str"
        , ""
        , "fn xiu {|@args|"
        , "  var bin = " <> qBin
        , "  if (not-eq (count $args) 1) {"
        , "    (external $bin) $@args"
        , "    return"
        , "  }"
        , "  var target = $args[0]"
        , "  if (or (str:has-prefix $target '-') (eq $target 'list') (eq $target 'init') (eq $target '__resolve')) {"
        , "    (external $bin) $@args"
        , "    return"
        , "  }"
        , ""
        , "  var resolved = ((external $bin) __resolve json $target | from-json)"
        , "  cd $resolved[location]"
        , ""
        , "  if (and (os:is-regular .envrc) (has-external direnv)) {"
        , "    var env-script = (direnv export elvish | slurp)"
        , "    if (not-eq (str:trim-space $env-script) '') {"
        , "      eval $env-script"
        , "    }"
        , "  } elif (and (os:is-regular devenv.nix) (has-external devenv)) {"
        , "    if (not-eq $resolved[hook_script] '') {"
        , "      devenv shell -- sh -c $resolved[hook_script]"
        , "    }"
        , "    if (not-eq $resolved[editor] '') {"
        , "      devenv shell -- sh -c $resolved[editor]"
        , "    }"
        , "    return"
        , "  }"
        , ""
        , "  if (not-eq $resolved[hook_script] '') {"
        , "    sh -c $resolved[hook_script]"
        , "  }"
        , "  if (not-eq $resolved[editor] '') {"
        , "    sh -c $resolved[editor]"
        , "  }"
        , "}"
        ]
