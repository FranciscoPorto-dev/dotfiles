function vpn --description 'U.Porto VPN (vpn.up.pt): vpn [on|remote|off|status]'
    set -l cmd $argv[1]
    if test -z "$cmd"
        if ip link show tun0 &>/dev/null
            set cmd off
        else
            set cmd on
        end
    end
    switch $cmd
        case on up remote
            set -l opts --cookie-cache --background
            # Over SSH (or with `vpn remote`) sign in from a browser on another
            # Tailscale device and paste the result back into this terminal.
            if test "$cmd" = remote; or set -q SSH_CONNECTION
                set -l ts_ip (tailscale ip -4 2>/dev/null)
                if test -z "$ts_ip"
                    echo "vpn: Tailscale is not connected, so remote sign-in won't work"
                    return 1
                end
                set -a opts --browser=remote --browser-listen=$ts_ip[1]
            else
                # sign in in a tab of the default browser (Ardia)
                set -a opts --browser=default
            end
            sudo -E gpclient connect vpn.up.pt $opts
        case off down
            sudo gpclient disconnect
        case status st
            if ip link show tun0 &>/dev/null
                echo "VPN: connected (tun0)"
                ip -4 -br addr show tun0
            else
                echo "VPN: disconnected"
            end
        case '*'
            echo "usage: vpn [on|remote|off|status]   (no arg = toggle, remote = sign in from another device)"
            return 1
    end
end
