#!/bin/sh
# From laugga/ops-templates: change it there.
set -eu
set -f # tag and branch names are never globs

die() { echo "version.sh: $*" >&2; exit 1; }
matches() { printf '%s\n' "$1" | grep -Eq "$2"; }

RELEASE_TAG='^[0-9]+\.[0-9]+\.[0-9]+(-(beta|rc)\.[0-9]+)?$'
# An old alpha tag still gives a version, though no build is made from one.
HISTORICAL_TAG='^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$'
FINAL='^[0-9]+\.[0-9]+\.[0-9]+$'

if [ "${1:-}" = -C ]; then
  [ -n "${2:-}" ] || die "-C needs a directory"
  cd "$2" || die "cannot cd to $2"
  shift 2
fi
case ${1:-} in
  ''|lane|version|build-number|full-version|commit|check-deployable|check-release|build-flags|info-plist-write) ;;
  *) die "unknown argument '$1' — lane, version, build-number, full-version, commit, check-deployable, check-release, build-flags or info-plist-write" ;;
esac

if [ "${1:-}" = info-plist-write ]; then
  shift
  info= settings= settings_key=
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || die "$1 needs a value"
    case $1 in
      --info-plist)     info=$2 ;;
      --settings-plist) settings=$2 ;;
      --settings-key)   settings_key=$2 ;;
      *) die "unknown option $1" ;;
    esac
    shift 2
  done
  [ -n "$info" ] || die "usage: version.sh info-plist-write --info-plist <path> [--settings-plist <path> --settings-key <key>]"
  [ -f "$info" ] || die "no Info.plist at $info"
  if [ -n "$settings$settings_key" ]; then
    [ -n "$settings" ] && [ -n "$settings_key" ] || die "--settings-plist and --settings-key go together"
    [ -f "$settings" ] || die "no Settings plist at $settings"
  fi
  buddy=/usr/libexec/PlistBuddy
  command -v plutil >/dev/null && [ -x "$buddy" ] || die "needs plutil and $buddy — macOS only"
  # A tracked file would make the tree dirty, and the next build with it.
  for f in "$info" "$settings"; do
    [ -n "$f" ] || continue
    ! git ls-files --error-unmatch "$f" >/dev/null 2>&1 \
      || die "$f is tracked by git; info-plist-write writes only a built product"
  done
  set -- info-plist-write
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  case ${1:-} in
    build-flags) exit 0 ;;
    info-plist-write) echo "warning: building outside Git. Leaving the version untouched."; exit 0 ;;
    *) die "$(pwd) is not a git checkout" ;;
  esac
fi
# Before the cd below: the plists are named from where the script was run.
abs() { (cd "$(dirname "$1")" && printf '%s/%s\n' "$(pwd -P)" "$(basename "$1")"); }
if [ "${1:-}" = info-plist-write ]; then
  info=$(abs "$info")
  shown_settings=$settings
  [ -z "$settings" ] || settings=$(abs "$settings")
fi
cd "$(git rev-parse --show-toplevel)"

# Untracked files don't count, or build output nobody ignored would mark every
# build dirty.
is_dirty() {
  set --
  old_ifs=$IFS
  IFS=:
  for p in ${VERSION_DIRTY_EXCLUDE:-}; do
    [ -z "$p" ] || set -- "$@" ":(exclude)$p"
  done
  IFS=$old_ifs
  [ -n "$(git status --porcelain --untracked-files=no -- . "$@")" ]
}

if [ "${1:-}" = check-deployable ]; then
  ! is_dirty || die "not deploying: uncommitted changes — commit and push them first"
  if ! b=$(git symbolic-ref -q --short HEAD); then
    [ -n "$(git branch -r --contains HEAD)" ] \
      || die "not deploying: HEAD is detached and its commit is on no pushed branch — push it, or build from a branch"
    exit 0
  fi
  git rev-parse -q --verify '@{upstream}' >/dev/null 2>&1 \
    || die "not deploying: $b has no upstream — git push -u origin $b"
  n=$(git rev-list --count '@{upstream}..HEAD')
  [ "$n" = 0 ] || die "not deploying: $n commit(s) on $b not pushed — git push"
  exit 0
fi

if [ "${1:-}" = check-release ]; then
  tag=
  if [ "${GITHUB_REF_TYPE:-}" = tag ]; then
    tag=${GITHUB_REF_NAME:-}
  else
    for t in $(git tag --points-at HEAD); do
      if matches "$t" "$FINAL"; then tag=$t; break; fi
    done
  fi
  matches "$tag" "$FINAL" || die "not releasing: HEAD is not a final tag X.Y.Z"
  commit=$(git rev-parse 'HEAD^{commit}')
  # A tag CI names may be on another commit than the one checked out.
  [ "$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null)" = "$commit" ] \
    || die "not releasing: tag $tag does not point at HEAD ($commit)"
  on=
  for line in $(git for-each-ref --format='%(refname:short)' \
      refs/remotes/origin/dev 'refs/remotes/origin/release/*'); do
    case $line in
      origin/dev) ;;
      *) matches "$line" '^origin/release/[0-9]+\.[0-9]+\.[0-9]+$' || continue ;;
    esac
    if git merge-base --is-ancestor "$commit" "$line"; then
      on=${line#origin/}
      break
    fi
  done
  [ -n "$on" ] || die "not releasing: $tag is $commit, on neither dev nor a release/X.Y.Z branch"
  exit 0
fi

COMMIT=$(git rev-parse HEAD)
sha=$(git rev-parse --short=7 HEAD)

tag=${VERSION_TAG:-${CI_TAG:-}}
if [ -z "$tag" ] && [ "${GITHUB_REF_TYPE:-}" = tag ]; then tag=${GITHUB_REF_NAME:-}; fi
branch=
if [ -z "$tag" ]; then
  branch=${VERSION_BRANCH:-${CI_PULL_REQUEST_SOURCE_BRANCH:-${CI_BRANCH:-${GITHUB_HEAD_REF:-}}}}
  if [ -z "$branch" ] && [ "${GITHUB_REF_TYPE:-}" = branch ]; then branch=${GITHUB_REF_NAME:-}; fi
  [ -n "$branch" ] || branch=$(git symbolic-ref -q --short HEAD || true)
fi
if [ -z "$tag$branch" ]; then
  # The final tag wins, then rc, then beta: an approved rc's commit carries its
  # final X.Y.Z as well.
  for t in $(git tag --points-at HEAD); do
    matches "$t" "$RELEASE_TAG" || continue
    if matches "$t" "$FINAL"; then tag=$t; break; fi
    case $t in
      *-rc.*) tag=$t ;;
      *) [ -n "$tag" ] || tag=$t ;;
    esac
  done
fi

# The nearest tag rather than the highest, so a line only sees its own tags.
latest_version() {
  excl=
  while :; do
    t=$(git describe --tags --abbrev=0 --match '[0-9]*' $excl HEAD 2>/dev/null) || { echo 0.0.0; return; }
    if matches "$t" "$HISTORICAL_TAG"; then echo "${t%%-*}"; return; fi
    excl="$excl --exclude=$t"
  done
}

integration_branch() {
  if [ -n "${VERSION_INTEGRATION_BRANCH:-}" ]; then echo "$VERSION_INTEGRATION_BRANCH"; return; fi
  if [ "$branch" = dev ] \
    || git show-ref -q --verify refs/heads/dev \
    || git show-ref -q --verify refs/remotes/origin/dev; then
    echo dev
    return
  fi
  d=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)
  d=${d#origin/}
  echo "${d:-main}"
}

label() {
  lower=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  prefixes=$(printf '%s' "${VERSION_TASK_PREFIXES:-LM OPS}" | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/|/g')
  id=$(printf '%s\n' "$lower" | sed -nE "s#^(.*/)?(($prefixes)-[0-9]+)([-/].*)?\$#\2#p")
  if [ -n "$id" ]; then
    printf '%s' "$id" | tr '[:lower:]' '[:upper:]'
  else
    printf '%s' "$1" | sed -E 's/[^0-9A-Za-z.]+/-/g; s/^-+//; s/-+$//'
  fi
}

if [ -n "$tag" ]; then
  matches "$tag" "$RELEASE_TAG" \
    || die "tag '$tag' is not X.Y.Z, X.Y.Z-beta.N or X.Y.Z-rc.N"
  if t_commit=$(git rev-parse -q --verify "refs/tags/$tag^{commit}"); then
    [ "$t_commit" = "$COMMIT" ] || die "building tag $tag, but HEAD is not the commit it points at"
  fi
  VERSION=${tag%%-*}
  case $tag in
    *-beta.*) LANE=beta;   FULL_VERSION=$tag ;;
    *-rc.*)   LANE=rc;     FULL_VERSION=$VERSION ;;
    *)        LANE=public; FULL_VERSION=$VERSION ;;
  esac
elif [ -n "$branch" ]; then
  case $branch in
    release/*)
      VERSION=${branch#release/}
      matches "$VERSION" "$FINAL" || die "release branch '$branch' is not named release/X.Y.Z"
      LANE=integration
      FULL_VERSION=release-$VERSION+$sha
      ;;
    *)
      VERSION=$(latest_version)
      if [ "$branch" = "$(integration_branch)" ]; then
        LANE=integration
        FULL_VERSION=dev+$sha
      else
        LANE=working
        FULL_VERSION=$(label "$branch")+$sha
      fi
      ;;
  esac
else
  VERSION=$(latest_version)
  LANE=working
  FULL_VERSION=detached+$sha
fi

if [ -n "${VERSION_BUILD_NUMBER:-}" ]; then
  BUILD_NUMBER=$VERSION_BUILD_NUMBER
elif [ -n "${CI_BUILD_NUMBER:-}" ] && { [ "$LANE" = beta ] || [ "$LANE" = rc ]; }; then
  BUILD_NUMBER=$CI_BUILD_NUMBER
else
  [ "$(git rev-parse --is-shallow-repository)" != true ] \
    || die "shallow clone: the commit count would be wrong — git fetch --unshallow, or set VERSION_BUILD_NUMBER"
  BUILD_NUMBER=$(git rev-list --count HEAD)
fi
matches "$BUILD_NUMBER" '^[0-9]+$' || die "build number '$BUILD_NUMBER' is not a whole number"

if is_dirty; then FULL_VERSION=$FULL_VERSION-dirty; fi
matches "$FULL_VERSION" '^[0-9A-Za-z.+-]+$' || die "full version '$FULL_VERSION' has characters it shouldn't"

case ${1:-} in
  '')
    printf 'LANE=%s\nVERSION=%s\nBUILD_NUMBER=%s\nFULL_VERSION=%s\nCOMMIT=%s\n' \
      "$LANE" "$VERSION" "$BUILD_NUMBER" "$FULL_VERSION" "$COMMIT"
    ;;
  lane)         echo "$LANE" ;;
  version)      echo "$VERSION" ;;
  build-number) echo "$BUILD_NUMBER" ;;
  full-version) echo "$FULL_VERSION" ;;
  commit)       echo "$COMMIT" ;;
  build-flags)
    # PlatformIO shell-splits build_flags and unescapes it, so these backslashes are
    # literal. arduino-cli quotes differently: the sketch's build makes its own flags.
    printf '%s\n' "-DAPP_VERSION=\\\"$FULL_VERSION\\\" -DAPP_BUILD_NUMBER=$BUILD_NUMBER -DAPP_COMMIT=\\\"$COMMIT\\\""
    ;;
  info-plist-write)
    plutil -replace CFBundleShortVersionString -string "$VERSION" "$info"
    plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$info"
    plutil -replace OPSReleaseFullVersionString -string "$FULL_VERSION" "$info"
    plutil -replace OPSBuildGitCommit -string "$COMMIT" "$info"
    if [ -n "$settings" ]; then
      shown="$FULL_VERSION ($BUILD_NUMBER)"
      i=0
      found=
      while "$buddy" -c "Print :PreferenceSpecifiers:$i" "$settings" >/dev/null 2>&1; do
        k=$("$buddy" -c "Print :PreferenceSpecifiers:$i:Key" "$settings" 2>/dev/null || true)
        if [ "$k" = "$settings_key" ]; then
          "$buddy" -c "Set :PreferenceSpecifiers:$i:DefaultValue $shown" "$settings" 2>/dev/null \
            || "$buddy" -c "Add :PreferenceSpecifiers:$i:DefaultValue string $shown" "$settings"
          found=1
          break
        fi
        i=$((i + 1))
      done
      [ -n "$found" ] || die "no PreferenceSpecifiers item with Key '$settings_key' in $shown_settings"
    fi
    echo "version.sh: $LANE — $VERSION ($BUILD_NUMBER), $FULL_VERSION"
    ;;
esac
