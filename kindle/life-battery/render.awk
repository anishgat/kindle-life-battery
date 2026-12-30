# Input: pre-rasterized hex grayscale rows; output: binary PGM (no runtime fonts).
function text(s,kind,top,gap,    i,k,total,x,r,w) {
    gsub(/ /,"_",s)
    total=0
    for(i=1;i<=length(s);i++) total+=width[kind SUBSEP substr(s,i,1)]
    total+=gap*(length(s)-1)
    x=int((758-total)/2)
    for(i=1;i<=length(s);i++) {
        k=kind SUBSEP substr(s,i,1); w=width[k]
        for(r=0;r<height[k];r++)
            rows[top+r]=substr(rows[top+r],1,x) glyph[k SUBSEP r] substr(rows[top+r],x+w+1)
        x+=w+gap
    }
}
$1=="BASE" { section="base"; r=0; next }
$1=="GLYPH" { section="glyph"; key=$2 SUBSEP $3; width[key]=$4; height[key]=$5; r=0; next }
$1=="FILL" { section="fill"; r=350; next }
section=="fill" { fillrows[r++]=$0; next }
section=="base" { rows[r++]=$0; next }
section=="glyph" { glyph[key SUBSEP r++]=$0; next }
END {
    if (r==0 || ymd !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) exit 2
    calculate(ymd)
    text(percent,"large",514,0)
    split(ymd,a,"-")
    split("january february march april may june july august september october november december",months," ")
    text(sprintf("%d %s %04d",a[3],months[a[2]+0],a[1]),"small",837,0)
    # Match the displayed two-decimal LIVED percentage, filling left to right.
    fraction=(percent+0)/100
    if (fraction<0) fraction=0
    if (fraction>1) fraction=1
    fill=fraction>0 ? int(544*fraction+0.5)+2 : 0
    if (fraction>=1) fill=548
    for(y=350;y<=450;y++)
        rows[y]=substr(rows[y],1,105) substr(fillrows[y],106,fill) substr(rows[y],106+fill)
    # Avoid embedded NUL in awk implementations: level 1 is visually black.
    for(i=0;i<16;i++) palette[substr("0123456789ABCDEF",i+1,1)]=sprintf("%c",i==0?1:i*17)
    printf "P5\n758 1024\n255\n"
    for(y=0;y<1024;y++) {
        code=rows[y]
        if (!(code in decoded)) {
            line=code
            # Decode D before 4: grayscale 4 becomes byte 68, also ASCII 'D'.
            # No other replacement introduces a different undecoded hex key.
            gsub(/D/,palette["D"],line)
            for(i=0;i<16;i++) {
                if(i==13) continue
                digit=substr("0123456789ABCDEF",i+1,1)
                gsub(digit,palette[digit],line)
            }
            decoded[code]=line
        }
        printf "%s",decoded[code]
    }
}
