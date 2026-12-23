# The tablet's end of the USB cable: a network card (NCM) and a serial port (ACM).
# ../modules/usb-gadget.nix sets PRODUCT, HOST_MAC and DEVICE_MAC.
#
# It can run again: it changes nothing on a gadget that works. The controller is
# absent while the port is a USB host, or before its driver has started. Then
# this fails after a minute, and systemd tries again.
gadget=/sys/kernel/config/usb_gadget/tabs9u

# $1 = file, $2 = value. A bound gadget refuses writes, also of the same value.
set_to() {
  [ "$(cat "$1")" = "$2" ] || echo "$2" > "$1"
}

if [ -e "$gadget/UDC" ] && [ -n "$(cat "$gadget/UDC")" ]; then
  echo "already on $(cat "$gadget/UDC")"
  exit 0
fi

mkdir -p "$gadget"
cd "$gadget"
# The Linux Foundation's IDs for a gadget with more than one function.
set_to idVendor 0x1d6b
set_to idProduct 0x0104
set_to bcdDevice 0x0100
set_to bcdUSB 0x0200
mkdir -p strings/0x409 configs/c.1/strings/0x409
set_to strings/0x409/serialnumber "$(cat /proc/sys/kernel/hostname)"
set_to strings/0x409/manufacturer Samsung
set_to strings/0x409/product "$PRODUCT"
set_to configs/c.1/strings/0x409/configuration 'NCM + ACM'
set_to configs/c.1/MaxPower 250
for function in ncm.usb0 acm.usb0; do
  if [ ! -d "functions/$function" ]; then
    mkdir "functions/$function"
    if [ "$function" = ncm.usb0 ]; then
      echo "$HOST_MAC" > functions/ncm.usb0/host_addr
      echo "$DEVICE_MAC" > functions/ncm.usb0/dev_addr
    fi
  fi
  # configfs allows each function once per configuration, so ln -f fails too. It
  # takes a relative target from the current directory, unlike other filesystems.
  [ -L "configs/c.1/$function" ] || ln -s "$gadget/functions/$function" "configs/c.1/$function"
done

for _ in $(seq 60); do
  controllers=$(ls /sys/class/udc 2>/dev/null) || controllers=
  if [ -n "$controllers" ]; then
    # This tablet has one. Do not guess.
    if [ "$(wc -l <<< "$controllers")" != 1 ]; then
      echo "more than one USB device controller:" $controllers >&2
      exit 1
    fi
    echo "$controllers" > UDC
    echo "the cable is on $controllers"
    exit 0
  fi
  sleep 1
done
echo "no USB device controller after 60 seconds" >&2
exit 1
