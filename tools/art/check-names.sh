#!/bin/bash
# Every picture name the Swift code uses must exist in the asset catalog: a missing one shows as nothing in the game,
# and the type check can't see it.  bash tools/art/check-names.sh
cd "$(dirname "$0")/../.."
A=JomSnap/Resources/Assets.xcassets
names=$(grep -rhoE '"(Tile|Hero|Scene|World|Switch|Pal|Pull|Act|Boss|Target|Trophy|Camera|Star|Coin|Gem|Heart|Lantern|Durian|Rambutan|Mangosteen|Chili|Pineapple|Coconut|Firecracker|Gasing|Drum|Bomb|StormCloud|Meteor|Crab|IceBall|Ghost|Takraw|Orange|Mango|Moon|Soccer|Potato|Balloon|Ink|Crate|GiftBox|IceBlock|Speaker)[A-Za-z]*"' JomSnap --include=*.swift | tr -d '"' | sort -u)
for w in Tiger Tapir Orangutan Hornbill SunBear; do names="$names Watch$w Watch${w}Back"; done
for b in Tapir Mousedeer Hornbill Orangutan; do names="$names Pal$b Face$b"; done
for t in $(echo "$names" | grep -oE 'Tile[A-Za-z]+' | sort -u); do names="$names ${t/Tile/Hero}"; done
bad=0
for n in $names; do
  case $n in Tile|Hero|Pal|Pull|Boss|Balloon) continue;; esac
  [ -d "$A/$n.imageset" ] || { echo "missing: $n"; bad=1; }
done
for d in $A/*.imageset; do n=$(basename "$d" .imageset); echo "$names" | grep -qw "$n" || echo "not used: $n"; done
[ $bad = 0 ] && echo "All picture names found"
