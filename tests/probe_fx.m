%FX(R) ; probe: I/E inline en modo rutina
 W "FX: R=[",R,"]",!
 S RC=R
 I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_"X"_$C(34)_")" E  S RC=R_"("_$C(34)_"X"_$C(34)_")"
 W "FX: RC=[",RC,"]",!
 Q
