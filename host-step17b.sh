#!/bin/bash
# host-step17b.sh - build 17 fix: rewrite the keyboard toggle to use the
# VirtualKeyboard "active" PROPERTY (Plasma 6.8 KWin has no setActive
# method -- proven live in the build-17 confirmation VM: the method call
# returned "Cannot find ... setActive", the property set hides/shows).
set -x
S=/tmp/payload7/bedrock/strata/arch
cat > /tmp/toggle-kb <<'EOF'
#!/bin/sh
# BayouOS: toggle the on-screen keyboard (Claw profile panel button).
# KWin's VirtualKeyboard DBus object exposes "active" as a read/write
# property (there is no setActive method on Plasma 6.8) and a
# forceActivate() call that shows the keyboard even when no text field
# has focus -- games like PokeMMO never ask for it themselves.
QDBUS=$(command -v qdbus6 || command -v qdbus)
[ -n "$QDBUS" ] || exit 0
SVC=org.kde.KWin
OBJ=/VirtualKeyboard
IFACE=org.kde.kwin.VirtualKeyboard
vis=$($QDBUS $SVC $OBJ $IFACE.visible 2>/dev/null)
if [ "$vis" = "true" ]; then
    $QDBUS $SVC $OBJ $IFACE.active false
else
    $QDBUS $SVC $OBJ $IFACE.active true
    $QDBUS $SVC $OBJ $IFACE.forceActivate
fi
exit 0
EOF
sudo -n install -m755 /tmp/toggle-kb $S/usr/local/bin/bayouos-toggle-keyboard
sh -n $S/usr/local/bin/bayouos-toggle-keyboard && echo TOGGLE-SYNTAX-OK
grep -c "setActive" $S/usr/local/bin/bayouos-toggle-keyboard || echo NO-SETACTIVE-LEFT
echo STEP17B-DONE
