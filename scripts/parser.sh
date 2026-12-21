#!/usr/bin/env bash

pushd . > '/dev/null';
SCRIPT_PATH="${BASH_SOURCE[0]:-$0}";
while [ -h "$SCRIPT_PATH" ];
do
    cd "$( dirname -- "$SCRIPT_PATH"; )";
    SCRIPT_PATH="$( readlink -f -- "$SCRIPT_PATH"; )";
done
cd "$( dirname -- "$SCRIPT_PATH"; )" > '/dev/null';
SCRIPT_PATH="$( pwd; )";
popd  > '/dev/null';

read-array() {
  local -n __out=$1
  local __delim=${2:-$'\n'}
  local __input_cur __input_next=$(cat)
  __out=()
  while [[ "$__input_next" != "$__input_cur" ]]; do
      __input_cur=$__input_next
      __out+=("${__input_cur%%$__delim*}")
      __input_next=${__input_cur#*$__delim}
  done
}

echo-error() {
  local title="$1"
  local message="$2"
  echo "::error title=$title::$message"
}

file=${1--}

mkdir -p "$SCRIPT_PATH/../__decomp"
cd "$SCRIPT_PATH/../__decomp"

while IFS= read -r COMBINATION; do
  DELIMITER=' #!#!#!# '
  read-array arr "$DELIMITER" <<<"$COMBINATION"
  MOD_NAME="${arr[0]}"
  # allowed characters: [a-zA-Z][^\\/:*?&lt;&gt;&quot;|]+
  MOD_NAME=${MOD_NAME//[\';]/}
  MOD_URL="${arr[1]}"
  mkdir -p "$SCRIPT_PATH/../__decomp/$MOD_NAME"
  cd "$SCRIPT_PATH/../__decomp/$MOD_NAME"

  if [ -z ${MOD_URL##*.dll} ] ; then
    #echo "downloading '$MOD_URL' as '$MOD_NAME.dll'"
    curl -kLSsf --clobber -o "$MOD_NAME.dll" "$MOD_URL"
  elif [ -z ${MOD_URL##*.zip} ] ; then
    #echo "downloading '$MOD_URL' as '$MOD_NAME.zip'"
    curl -kLSsf --clobber -o "$MOD_NAME.zip" "$MOD_URL"
    unzip -n -qq "$MOD_NAME.zip"
    rm "$MOD_NAME.zip"
  else
    cd "$SCRIPT_PATH/../__decomp"
    rm -r "$SCRIPT_PATH/../__decomp/$MOD_NAME"
    continue
  fi
  if [ $(find "$SCRIPT_PATH/../__decomp/$MOD_NAME/" -maxdepth 1 -type f -name '*.dll' | wc -l) -lt 1 ]; then
    echo-error "Check" "Mod '$MOD_NAME' has no .dll files available!"
  else
    readarray -t -d '' allDllFiles < <(find "$SCRIPT_PATH/../__decomp/$MOD_NAME/" -type f -name '*.dll' -print0)

    ilspycmd.cmd --ignore-decompilation-errors --outputdir "$SCRIPT_PATH/../__decomp/$MOD_NAME/" "${allDllFiles[@]}" &>"$SCRIPT_PATH/../__decomp/$MOD_NAME/tmp.log"
    if [ $? -ne 0 ]; then
      echo-error "Check" "Mod '$MOD_NAME' caused errors during decompilation!"
      echo-error "Check" "$(cat "$SCRIPT_PATH/../__decomp/$MOD_NAME/tmp.log")"
    fi

    scanResults=0
    for checkScriptFile in "$SCRIPT_PATH/../checks"/*.sh; do
      if [ -f "$checkScriptFile" ]; then 
        "$checkScriptFile" "$MOD_NAME" "$SCRIPT_PATH/../__decomp/$MOD_NAME/"
        $((scanResults=scanResults+$?))
      fi 
    done
    
    if [ $scanResults -gt 0 ]; then
      echo-error "Check" "Mod '$MOD_NAME' has $scanResults scan results!"
    fi
  fi

  cd "$SCRIPT_PATH/../__decomp"
  rm -r "$SCRIPT_PATH/../__decomp/$MOD_NAME"
done < <(cat -- "$file")
