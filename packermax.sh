#!/bin/bash

# PackerMax: Compress, split, and extract archives
# Without arguments it only prints the help (see usage below); packing needs an explicit argument.

ARCHIVE_NAME="dir"
DEFAULT_FORMAT="zip"
FORMAT="$DEFAULT_FORMAT"
PASSWORD="siusiak"  # Default password
USE_PASSWORD=true
SPLIT_SIZE=""
EXTRACT_MODE=false
UPLOAD_MODE=false

usage() {
    local prog="${0##*/}"
    cat <<EOF
PackerMax: compress, split and extract archives

Usage: $prog [FORMAT] [OPTIONS]

Packs the current directory into .packed/ (hidden files at its top level are skipped).
Without arguments it prints this help and touches nothing.

Formats:
  zip                    password-protected unless --no-password (default format)
  tar.gz tar.xz tar.bz2  never password-protected

Options:
  --password=PASSWORD  ZIP password (default: $PASSWORD)
  --no-password        create the ZIP without a password
  --split=SIZE         split the archive into parts, e.g. --split=10mb
  --extract            join and extract the split archive from .packed/
  --bashupload         upload the packed files to bashupload.com
  -h, --help           show this help

Examples:
  $prog zip              pack the current directory as .packed/dir.zip
  $prog tar.xz --split=100mb
  $prog --extract
EOF
}

# A bare call (e.g. a click in the application menu, which starts in $HOME) must not pack anything.
if (($# == 0)); then
    usage
    exit 0
fi

# Help wins over every other argument.
for arg in "$@"; do
    case "$arg" in
        -h|--help|help) usage; exit 0 ;;
    esac
done

# Parse arguments
for arg in "$@"; do
    case "$arg" in
        --password=*)
            PASSWORD="${arg#*=}"
            ;;
        --no-password)
            USE_PASSWORD=false
            ;;
        --split=*)
            SPLIT_SIZE="${arg#*=}"
            SPLIT_SIZE=${SPLIT_SIZE,,}  # Convert to lowercase
            SPLIT_SIZE=${SPLIT_SIZE//mb/M}  # Convert 'mb' to 'M'
            SPLIT_SIZE=${SPLIT_SIZE//gb/G}  # Convert 'gb' to 'G'
            ;;
        --extract)
            EXTRACT_MODE=true
            ;;
        --bashupload)
            UPLOAD_MODE=true
            ;;
        zip|tar.gz|tar.xz|tar.bz2)
            FORMAT="$arg"
            ;;
        *)
            echo "Unknown option: $arg (see ${0##*/} --help)" >&2
            exit 1
            ;;
    esac
done

create_extract_script() {
    cat <<EOF > .packed/extract.sh
#!/bin/bash
echo "[*] Extracting archive in \$(pwd)..."

if ls dir.zip.* 1>/dev/null 2>&1; then
    cat dir.zip.* > dir.zip && unzip dir.zip && rm dir.zip.* && rm dir.zip
elif ls dir.tar.gz.* 1>/dev/null 2>&1; then
    cat dir.tar.gz.* > dir.tar.gz && tar -xvf dir.tar.gz && rm dir.tar.gz.* && rm dir.tar.gz
elif ls dir.tar.xz.* 1>/dev/null 2>&1; then
    cat dir.tar.xz.* > dir.tar.xz && tar -xvf dir.tar.xz && rm dir.tar.xz.* && rm dir.tar.xz
elif ls dir.tar.bz2.* 1>/dev/null 2>&1; then
    cat dir.tar.bz2.* > dir.tar.bz2 && tar -xvf dir.tar.bz2 && rm dir.tar.bz2.* && rm dir.tar.bz2
else
    echo "[!] No split archive found!"
    exit 1
fi

echo "[✔] Extraction complete!"
rm -- "\$0"
EOF
    chmod +x .packed/extract.sh
    echo "[✔] Added .packed/extract.sh for easy extraction."
}

extract() {
    echo "[*] Extracting from .packed/..."
    cd .packed || { echo "[!] .packed/ not found!"; exit 1; }
    ./extract.sh
    exit 0
}

upload() {
    echo "[*] Uploading packed files to bashupload.com..."
    > msg.md  # Clear msg.md before appending

    for file in .packed/*; do
        [[ -f "$file" ]] || continue
        echo "[*] Uploading $file..."
        curl bashupload.com -T "$file" >> msg.md
        echo "" >> msg.md
    done

    echo "[✔] Upload complete! Links saved in msg.md."
    cat msg.md
}

pack() {
    mkdir -p .packed  # Ensure .packed/ exists

    case "$FORMAT" in
        zip)
            if [[ "$USE_PASSWORD" == true ]]; then
                zip_cmd="zip -r -P \"$PASSWORD\" \"${ARCHIVE_NAME}.zip\" ./*"
                echo "[*] Using password: $PASSWORD"
            else
                zip_cmd="zip -r \"${ARCHIVE_NAME}.zip\" ./*"
                echo "[*] No password used for ZIP."
            fi

            if [[ -n "$SPLIT_SIZE" ]]; then
                eval "$zip_cmd" && split -b "$SPLIT_SIZE" -d "${ARCHIVE_NAME}.zip" ".packed/${ARCHIVE_NAME}.zip."
                rm "${ARCHIVE_NAME}.zip"
                create_extract_script
                echo "[✔] Split into .packed/${ARCHIVE_NAME}.zip.00X"
            else
                eval "$zip_cmd" && mv "${ARCHIVE_NAME}.zip" .packed/
            fi
            ;;
        tar.gz|tar.xz|tar.bz2)
            tar_cmd="tar -cf - ./*"

            case "$FORMAT" in
                tar.gz) tar_cmd+=" | gzip" ;;
                tar.xz) tar_cmd+=" | xz" ;;
                tar.bz2) tar_cmd+=" | bzip2" ;;
            esac

            if [[ -n "$SPLIT_SIZE" ]]; then
                eval "$tar_cmd" | split -b "$SPLIT_SIZE" -d - ".packed/${ARCHIVE_NAME}.${FORMAT}."
                create_extract_script
                echo "[✔] Split into .packed/${ARCHIVE_NAME}.${FORMAT}.00X"
            else
                eval "$tar_cmd -c > ${ARCHIVE_NAME}.${FORMAT}" && mv "${ARCHIVE_NAME}.${FORMAT}" .packed/
            fi
            ;;
        *)
            echo "Unsupported format: $FORMAT"
            echo "Supported formats: zip, tar.gz, tar.xz, tar.bz2"
            exit 1
            ;;
    esac
    echo "[✔] Packed as .packed/${ARCHIVE_NAME}.${FORMAT}"

    if [[ "$UPLOAD_MODE" == true ]]; then
        upload
    fi
}

# Run extraction if --extract is used
if [[ "$EXTRACT_MODE" == true ]]; then
    extract
else
    pack
fi
