# PackerMax
Compress, split, and extract archives

```sh
pkmax                        # show the help (packs nothing)
pkmax zip                    # pack the current directory into .packed/dir.zip
pkmax zip --no-password      # the same, without a password
pkmax tar.xz --split=100mb   # split the archive into parts
pkmax --extract              # join and extract the parts from .packed/
```

Packing always needs an explicit argument: a bare `pkmax` only prints the help.
