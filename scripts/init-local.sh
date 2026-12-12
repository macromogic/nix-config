# Create this machine's own flake from templates/local: a nix-config preset
# plus local.nix for what only this machine needs (flake.nix,
# lib.mkLocalHome). Writes the files and stops; switching is up to you.
# TEMPLATE and CURRENT_PRESET come from the wrapper (common.nix).

usage() {
  cat >&2 <<USAGE
usage: nix-config-init-local [-p PRESET] [-d DIR] [-u URL]
  -p PRESET  nix-config preset to build on (default: ${CURRENT_PRESET:-none, this machine already has its own flake})
  -d DIR     where to create the flake, under \$HOME (default: ~/.config/nix-local)
  -u URL     the nix-config input (default: github:macromogic/nix-config)
USAGE
  exit 2
}

preset=$CURRENT_PRESET dir=$HOME/.config/nix-local url=
while getopts p:d:u:h opt; do
  case $opt in
    p) preset=$OPTARG ;;
    d) dir=$OPTARG ;;
    u) url=$OPTARG ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 0 ]] || usage
[[ -n $preset ]] || { echo "nix-config-init-local: give a preset with -p" >&2; usage; }
case $preset in
  *[!A-Za-z0-9@._-]*) echo "nix-config-init-local: bad preset name: $preset" >&2; exit 2 ;;
esac

mkdir -p "$dir"
dir=$(cd "$dir" && pwd -P)
home=$(cd "$HOME" && pwd -P)
case $dir in
  "$home"/*) repo=${dir#"$home"/} ;;
  *) echo "nix-config-init-local: $dir is not under \$HOME" >&2; exit 1 ;;
esac
for f in flake.nix local.nix; do
  if [[ -e $dir/$f ]]; then
    echo "nix-config-init-local: $dir/$f already exists; not touching it" >&2
    exit 1
  fi
done

sed -e "s|@preset@|$preset|" -e "s|@repo@|$repo|" "$TEMPLATE/flake.nix" >"$dir/flake.nix"
if [[ -n $url ]]; then
  sed -i.bak "s|github:macromogic/nix-config|$url|" "$dir/flake.nix"
  rm -f "$dir/flake.nix.bak"
fi
cp "$TEMPLATE/local.nix" "$dir/local.nix"
chmod u+w "$dir/flake.nix" "$dir/local.nix"

cat <<NEXT
Created $dir/flake.nix (preset $preset) and $dir/local.nix.
Next:
  1. Put this machine's additions in $dir/local.nix.
  2. Check:  nix build --no-link '$dir#homeConfigurations.local.activationPackage'
  3. Apply:  home-manager switch --flake '$dir#local'
From then on the daily autoupdate updates $dir/flake.lock and switches from
$dir; the old nix-config checkout is no longer used by it. If you make $dir
a git repository, git add its files: flakes only see tracked files.
NEXT
