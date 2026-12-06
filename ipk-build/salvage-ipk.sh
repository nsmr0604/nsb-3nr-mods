#!/bin/sh
# salvage-ipk.sh - インストール済みパッケージから .ipk を復元する
#
# 対象: OpenWrt 系ファームウェア (opkg 0.1.8 / busybox) を搭載した NSB-3NR など
#       /usr/lib/opkg/info に control/list/conffiles/postinst... が残っている機種
#
# 使い方:
#   sh salvage-ipk.sh -a                    # 未生成のものだけ復元
#   sh salvage-ipk.sh -a -f                 # 全部作り直す
#   sh salvage-ipk.sh bash curl nginx       # 指定パッケージのみ
#   sh salvage-ipk.sh -n -a                 # 何が作られるかだけ表示 (dry-run)
#   sh salvage-ipk.sh -a -i                 # 復元 + opkg 用 Packages を生成
#   sh salvage-ipk.sh -I                    # Packages の生成だけ
#
# オプション:
#   -o DIR   出力ディレクトリ (既定: ./salvage)
#   -w DIR   作業ディレクトリ (既定: /tmp/salvage-work)
#   -a       インストール済みの全パッケージを対象にする
#   -f       既に .ipk があっても作り直す (既定はスキップ)
#   -s       .list が空のパッケージをスキップする
#   -n       ドライラン (ファイルを作らない)
#   -i       Packages / Packages.gz を生成する
#   -I       Packages / Packages.gz の生成だけを行う
#   -q       進捗表示を抑制する
#   -k       失敗時に作業ディレクトリを残す
#   -h       このヘルプ
#
# 2018 年版スクリプトからの修正点:
#   1. `cd $OLDPD` の誤記を廃止し、ar をサブシェル内で実行 (cwd を壊さない)
#   2. `cp` を `cp -a` に変更 (シンボリックリンク / モード / 所有者 / mtime を保持)
#   3. control から opkg が追記した `Status:` 行を除去
#   4. `.list` が空のパッケージを検出 (既定は control のみの ipk を作る / -s で除外)
#   5. 消えているファイルを検出して件数報告 (MISSING)
#   6. 出力名を `<name>_<version>_<arch>.ipk` に統一し、`:` を `_` に置換
#   7. 生成物を自動検証 (ar メンバー 3 個 / control の Package 行 / data の件数)
#   8. 二重起動をロックで防止 (同じ作業ディレクトリを壊し合うのを防ぐ)
#   9. レポートを package 単位で集約 (再実行しても重複行が残らない)
#  10. 中断時に作業ディレクトリとロックを掃除 (trap)
#  11. `.list` の `..` など危険なパスを拒否
#  12. gzip -n でタイムスタンプを埋め込まない
#
# 注意:
#   - conffiles は「現在の」内容で固めるため、利用者が編集した設定もそのまま入る
#   - ハードリンクは通常ファイルとして復元される
#   - パッケージ側で削除済みのファイルは復元できない (MISSING に計上)
#   - 所有者を保持するには root で実行する

set -u

INFO_DIR=${INFO_DIR:-/usr/lib/opkg/info}
OUTDIR=./salvage
WORKBASE=/tmp/salvage-work
ALL=0
FORCE=0
SKIP_EMPTY=0
DRYRUN=0
INDEX=0
INDEX_ONLY=0
QUIET=0
KEEP=0

LOCKDIR=
CURWORK=
LOCKED=0

usage() {
    awk 'NR > 1 && /^set -u/ { exit }
         NR > 1 { sub(/^# ?/, ""); print }' "$0"
    exit 0
}

die() {
    echo "ERROR: $*" >&2
    exit 2
}

while [ $# -gt 0 ]; do
    case "$1" in
        -o) OUTDIR=$2; shift 2 ;;
        -w) WORKBASE=$2; shift 2 ;;
        -a) ALL=1; shift ;;
        -f) FORCE=1; shift ;;
        -s) SKIP_EMPTY=1; shift ;;
        -n) DRYRUN=1; shift ;;
        -i) INDEX=1; shift ;;
        -I) INDEX=1; INDEX_ONLY=1; shift ;;
        -q) QUIET=1; shift ;;
        -k) KEEP=1; shift ;;
        -h|--help) usage ;;
        --) shift; break ;;
        -*) echo "unknown option: $1" >&2; usage ;;
        *) break ;;
    esac
done

# --- 前提チェック ---------------------------------------------------------
for c in ar tar gzip sed awk; do
    command -v "$c" >/dev/null 2>&1 || die "$c が見つかりません"
done
[ -d "$INFO_DIR" ] || die "$INFO_DIR がありません"

if [ "$(id -u)" != 0 ]; then
    echo "WARN: root ではありません。所有者/一部の権限は保持されません" >&2
fi

# --- 対象リスト -----------------------------------------------------------
PKGS=
if [ "$ALL" = 1 ]; then
    PKGS=$(cd "$INFO_DIR" && ls -1 *.control 2>/dev/null | sed 's/\.control$//')
elif [ $# -gt 0 ]; then
    PKGS="$*"
fi
if [ "$INDEX_ONLY" = 0 ] && [ -z "$PKGS" ]; then
    usage
fi

cleanup() {
    if [ -n "$CURWORK" ] && [ "$KEEP" = 0 ]; then
        rm -rf "$CURWORK"
    fi
    if [ "$LOCKED" = 1 ]; then
        rm -rf "$LOCKDIR"
    fi
}

# --- 出力先 / ロック ------------------------------------------------------
if [ "$DRYRUN" = 0 ]; then
    case "$WORKBASE" in
        /|""|/*/../*) die "作業ディレクトリが不正です: $WORKBASE" ;;
    esac
    mkdir -p "$OUTDIR" || die "$OUTDIR を作成できません"
    OUTDIR=$(cd "$OUTDIR" && pwd) || die "$OUTDIR に移動できません"
    mkdir -p "$WORKBASE" || die "$WORKBASE を作成できません"

    LOCKDIR="$OUTDIR/.salvage.lock"
    if ! mkdir "$LOCKDIR" 2>/dev/null; then
        OLDPID=$(cat "$LOCKDIR/pid" 2>/dev/null)
        if [ -n "$OLDPID" ] && kill -0 "$OLDPID" 2>/dev/null; then
            die "別のプロセスが実行中です (pid $OLDPID / $LOCKDIR)"
        fi
        echo "WARN: 古いロックを解除します ($LOCKDIR)" >&2
        rm -rf "$LOCKDIR"
        mkdir "$LOCKDIR" || die "ロックを取得できません"
    fi
    LOCKED=1
    echo $$ > "$LOCKDIR/pid"
    trap 'cleanup' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    # ロック確保後に前回の残骸を掃除
    rm -rf "$WORKBASE"
    mkdir -p "$WORKBASE" || die "$WORKBASE を作成できません"
fi

REPORT="$OUTDIR/salvage-report.tsv"
REPORT_HEADER=$(printf 'package\tversion\tarch\tfiles\tlinks\tmissing\tbytes\tstatus')

# 旧形式 (7 列) のレポートを 8 列へ移行する
normalize_report() {
    [ -f "$REPORT" ] || return 0
    [ "$(sed -n '1p' "$REPORT")" = "$REPORT_HEADER" ] && return 0
    tmp="$REPORT.norm"
    printf '%s\n' "$REPORT_HEADER" > "$tmp"
    tail -n +2 "$REPORT" | awk -F'\t' '
        NF == 8 { print; next }
        NF == 7 { print $1 "\t" $2 "\t" $3 "\t" $4 "\t0\t" $5 "\t" $6 "\t" $7 }
    ' >> "$tmp"
    mv "$tmp" "$REPORT"
}

if [ "$DRYRUN" = 0 ]; then
    normalize_report
    [ -f "$REPORT" ] || printf '%s\n' "$REPORT_HEADER" > "$REPORT"
fi

OK=0
FAIL=0
SKIP=0
SKIP_EXIST=0

field() {  # field <control> <name>
    sed -n "s/^$2:[[:space:]]*//p" "$1" | head -n 1
}

build_one() {
    pkg=$1
    ctl="$INFO_DIR/$pkg.control"
    if [ ! -f "$ctl" ]; then
        [ "$QUIET" = 1 ] || echo "  SKIP  $pkg (control なし)"
        SKIP=$((SKIP + 1))
        return 0
    fi

    name=$(field "$ctl" Package)
    [ -n "$name" ] || name=$pkg
    ver=$(field "$ctl" Version)
    [ -n "$ver" ] || ver=0
    arch=$(field "$ctl" Architecture)
    [ -n "$arch" ] || arch=all

    list="$INFO_DIR/$name.list"
    nlist=0
    if [ -f "$list" ]; then
        nlist=$(awk 'NF{n++} END{print n+0}' "$list" 2>/dev/null)
        [ -n "$nlist" ] || nlist=0
    fi

    if [ "$SKIP_EMPTY" = 1 ] && [ "$nlist" = 0 ]; then
        [ "$QUIET" = 1 ] || echo "  SKIP  $name (list が空)"
        SKIP=$((SKIP + 1))
        return 0
    fi

    safe_ver=$(printf '%s' "$ver" | tr ':/' '__')
    out="$OUTDIR/${name}_${safe_ver}_${arch}.ipk"

    if [ "$DRYRUN" = 1 ]; then
        printf '  %-32s %-14s %-22s files=%s\n' "$name" "$ver" "$arch" "$nlist"
        OK=$((OK + 1))
        return 0
    fi

    if [ -f "$out" ] && [ "$FORCE" = 0 ]; then
        [ "$QUIET" = 1 ] || echo "  SKIP  $name (既存: $(basename "$out"))"
        SKIP_EXIST=$((SKIP_EXIST + 1))
        return 0
    fi

    w="$WORKBASE/$name"
    CURWORK="$w"
    rm -rf "$w"
    mkdir -p "$w/control" "$w/data" || { FAIL=$((FAIL + 1)); return 1; }

    # control: opkg が追記した Status 行を落とし、Architecture を補う
    sed '/^Status:/d' "$ctl" > "$w/control/control"
    grep -q '^Architecture:' "$w/control/control" || printf 'Architecture: %s\n' "$arch" >> "$w/control/control"
    printf '\n' >> "$w/control/control"

    # conffiles と maintainer scripts
    for s in conffiles preinst postinst prerm postrm; do
        if [ -f "$INFO_DIR/$name.$s" ]; then
            cp -p "$INFO_DIR/$name.$s" "$w/control/$s" || true
            case "$s" in
                conffiles) ;;
                *) chmod 0755 "$w/control/$s" ;;
            esac
        fi
    done

    # ファイル本体
    nfiles=0
    nlinks=0
    nmiss=0
    if [ -f "$list" ]; then
        while IFS= read -r line; do
            [ -n "$line" ] || continue
            case "$line" in
                /*) ;;
                *) nmiss=$((nmiss + 1))
                   [ "$QUIET" = 1 ] || echo "    INVALID (相対パス) $line"
                   continue ;;
            esac
            case "$line" in
                *..*) nmiss=$((nmiss + 1))
                      [ "$QUIET" = 1 ] || echo "    INVALID (.. を含む) $line"
                      continue ;;
            esac
            parent=${line%/*}
            if [ -L "$line" ]; then
                mkdir -p "$w/data$parent"
                if cp -a "$line" "$w/data$line"; then
                    nlinks=$((nlinks + 1))
                else
                    nmiss=$((nmiss + 1))
                fi
            elif [ -d "$line" ]; then
                mkdir -p "$w/data$line"
            elif [ -f "$line" ]; then
                mkdir -p "$w/data$parent"
                if cp -a "$line" "$w/data$line"; then
                    nfiles=$((nfiles + 1))
                else
                    nmiss=$((nmiss + 1))
                fi
            else
                nmiss=$((nmiss + 1))
                [ "$QUIET" = 1 ] || echo "    MISSING $line"
            fi
        done < "$list"
    fi

    # パッケージング (gzip -n でタイムスタンプを埋め込まない)
    rm -f "$out"
    if ! ( cd "$w/control" && tar -cf - . | gzip -9n > ../control.tar.gz ); then
        echo "  FAIL  $name (control.tar.gz)" >&2
        FAIL=$((FAIL + 1))
        [ "$KEEP" = 1 ] || { rm -rf "$w"; CURWORK=; }
        return 1
    fi
    if ! ( cd "$w/data" && tar -cf - . | gzip -9n > ../data.tar.gz ); then
        echo "  FAIL  $name (data.tar.gz)" >&2
        FAIL=$((FAIL + 1))
        [ "$KEEP" = 1 ] || { rm -rf "$w"; CURWORK=; }
        return 1
    fi
    printf '2.0\n' > "$w/debian-binary"
    if ! ( cd "$w" && ar r "$out" debian-binary control.tar.gz data.tar.gz >/dev/null 2>&1 ); then
        echo "  FAIL  $name (ar)" >&2
        FAIL=$((FAIL + 1))
        [ "$KEEP" = 1 ] || { rm -rf "$w"; CURWORK=; }
        return 1
    fi

    # 検証
    members=$(ar t "$out" 2>/dev/null | tr '\n' ' ')
    status=OK
    if [ "$members" != "debian-binary control.tar.gz data.tar.gz " ]; then
        status="BAD_MEMBERS"
    elif ! ar p "$out" control.tar.gz 2>/dev/null | tar -xzO ./control 2>/dev/null | grep -q '^Package:'; then
        status="BAD_CONTROL"
    elif ar p "$out" control.tar.gz 2>/dev/null | tar -xzO ./control 2>/dev/null | grep -q '^Status:'; then
        status="BAD_STATUS"
    else
        got=$(ar p "$out" data.tar.gz 2>/dev/null | tar -tz 2>/dev/null | wc -l)
        need=$((nfiles + nlinks))
        [ "$got" -ge "$need" ] || status="BAD_DATA"
    fi

    bytes=$(wc -c < "$out" 2>/dev/null)
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$name" "$ver" "$arch" "$nfiles" "$nlinks" "$nmiss" "$bytes" "$status" >> "$REPORT"

    if [ "$status" = OK ]; then
        OK=$((OK + 1))
        [ "$QUIET" = 1 ] || printf '  OK    %-30s %-12s files=%-4s links=%-3s miss=%-3s %sB\n' \
            "$name" "$ver" "$nfiles" "$nlinks" "$nmiss" "$bytes"
    else
        FAIL=$((FAIL + 1))
        echo "  FAIL  $name ($status)" >&2
        [ "$KEEP" = 1 ] || rm -rf "$w"
        CURWORK=
        return 1
    fi

    [ "$KEEP" = 1 ] || rm -rf "$w"
    CURWORK=
    return 0
}

# --- レポートの重複除去 (最後の 1 行を残す) -------------------------------
dedupe_report() {
    [ -f "$REPORT" ] || return 0
    tmp="$REPORT.tmp"
    awk -F'\t' '
        NR == 1 { next }
        { line[NR] = $0; key[NR] = $1; last[$1] = NR }
        END {
            for (i = 2; i <= NR; i++)
                if (last[key[i]] == i) print line[i]
        }
    ' "$REPORT" > "$tmp" && {
        printf '%s\n' "$REPORT_HEADER" > "$REPORT"
        cat "$tmp" >> "$REPORT"
    }
    rm -f "$tmp"
}

# --- 本体 -----------------------------------------------------------------
if [ "$INDEX_ONLY" = 0 ]; then
    echo "=== salvage-ipk ==="
    [ "$DRYRUN" = 1 ] && echo "  (dry-run)"
    echo "  info : $INFO_DIR"
    [ "$DRYRUN" = 0 ] && echo "  out  : $OUTDIR"

    for p in $PKGS; do
        build_one "$p"
    done

    [ "$DRYRUN" = 0 ] && dedupe_report

    echo
    echo "=== 集計 ==="
    echo "  成功: $OK / 失敗: $FAIL / 既存スキップ: $SKIP_EXIST / 対象外: $SKIP"
    if [ "$DRYRUN" = 0 ]; then
        echo "  レポート: $REPORT"
        echo "  ipk 数: $(ls -1 "$OUTDIR"/*.ipk 2>/dev/null | wc -l)"
    fi
fi

# --- Packages インデックス ------------------------------------------------
if [ "$INDEX" = 1 ] && [ "$DRYRUN" = 0 ]; then
    echo
    echo "=== Packages インデックス生成 ==="
    idx="$OUTDIR/Packages"
    tmp="$idx.tmp"
    : > "$tmp"
    count=0
    for f in "$OUTDIR"/*.ipk; do
        [ -f "$f" ] || continue
        base=$(basename "$f")
        ctl=$(ar p "$f" control.tar.gz 2>/dev/null | tar -xzO ./control 2>/dev/null | sed '/^Status:/d')
        [ -n "$ctl" ] || { echo "  WARN: control を読めません: $base" >&2; continue; }
        case "$ctl" in
            *Architecture:*) ;;
            *) ctl="$ctl
Architecture: all" ;;
        esac
        {
            printf '%s\n' "$ctl"
            printf 'Filename: %s\n' "$base"
            printf 'Size: %s\n' "$(wc -c < "$f")"
            printf 'MD5sum: %s\n' "$(md5sum "$f" 2>/dev/null | awk '{print $1}')"
            if command -v sha256sum >/dev/null 2>&1; then
                printf 'SHA256sum: %s\n' "$(sha256sum "$f" 2>/dev/null | awk '{print $1}')"
            fi
            printf '\n'
        } >> "$tmp"
        count=$((count + 1))
    done
    # ファイル名順 (パッケージ名順とほぼ一致) のまま確定
    mv "$tmp" "$idx"
    gzip -9n -c "$idx" > "$idx.gz"
    echo "  $count パッケージ"
    ls -l "$idx" "$idx.gz" 2>/dev/null
fi

[ "$FAIL" -gt 0 ] && exit 1
exit 0
