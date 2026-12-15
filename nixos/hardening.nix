# Kernel attack surface: defaults that no other module here owns. What belongs
# to one service is hardened beside it (sshd and the firewall in ./network.nix
# and ./tailscale.nix, sudo in ./default.nix).
_: {
  boot.kernel.sysctl = {
    # An ICMP redirect lets any host on the local network rewrite this one's
    # routes. The kernel accepts them by default, and connman's routes come
    # from DHCP, so none is ever wanted. A glob, not all + default: for
    # IPv4 an interface's own value counts too, and systemd's udev rule
    # applies a glob to every interface as it appears.
    "net.ipv4.conf.*.accept_redirects" = false;
    "net.ipv6.conf.*.accept_redirects" = false;
    "net.ipv4.conf.*.send_redirects" = false; # only a router sends them

    # Constant blinding for every JITed BPF program, against JIT spraying.
    # (Unprivileged BPF is already off in the kernel configuration.)
    "net.core.bpf_jit_harden" = 2;
    # Opening a tty must not load a line discipline (n_gsm, n_hdlc, slip):
    # old code, a steady source of local root exploits, unused here.
    "dev.tty.ldisc_autoload" = false;
  };

  # Protocols and filesystems nothing here speaks. Any user's socket() or a
  # plugged-in stick's mount would otherwise load them by alias, which a
  # blacklist entry stops; `modprobe <name>` by hand still works. Left out on
  # purpose: hfsplus (Mac disks), ntfs3, udf.
  boot.blacklistedKernelModules = [
    # network protocols
    "atm"
    "can"
    "ieee802154"
    "phonet"
    "rds"
    "sctp"
    "tipc"
    "x25"
    # line disciplines
    "n_gsm"
    "n_hdlc"
    # filesystems
    "cramfs"
    "hfs"
    "jffs2"
    "minix"
    "nilfs2"
  ];
}
