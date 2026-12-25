// cc -ISources tests/layout_test.c Sources/DHLayout.c -lm -o /tmp/t && /tmp/t
#include "DHLayout.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
int main(void) {
    // Hai dòng một câu, rồi một mục riêng ở xa, và chữ cột bên cạnh.
    DHLine a[] = {{20,100,300,20,0},{20,126,120,20,0},{20,200,80,20,0},{340,100,40,20,0}};
    assert(dh_group_lines(a, 4) == 3 && a[0].group == a[1].group && a[2].group != a[0].group && a[3].group != a[0].group);
    DHLine m[] = {{20,10,40,20,0},{20,36,200,20,0}};           // nhãn ngắn trên câu dài
    assert(dh_group_lines(m, 2) == 2);
    DHLine c[] = {{100,10,200,20,0},{150,34,100,20,0}};        // căn giữa
    assert(dh_group_lines(c, 2) == 1);
    DHLine t[] = {{20,10,300,40,0},{20,52,300,16,0}};          // tiêu đề to, mô tả nhỏ
    assert(dh_group_lines(t, 2) == 2);
    assert(dh_group_lines(0, 0) == 0);

    static uint8_t px[60 * 100 * 4];
    for (int i = 0; i < 6000; i++) { px[i*4] = 250; px[i*4+1] = 200; px[i*4+2] = 60; }
    for (int y = 20; y < 40; y++) for (int x = 30; x < 34; x++) { uint8_t *p = px + (y*100+x)*4; p[0]=20; p[1]=10; p[2]=80; }
    uint8_t bg[3], fg[3];
    dh_pick_colors(px, 100, 60, 400, 10, 10, 60, 40, bg, fg);
    assert(bg[0]==250 && bg[1]==200 && bg[2]==60 && fg[0]==20 && fg[2]==80);
    dh_pick_colors(px, 100, 60, 400, -50, -50, 500, 500, bg, fg); // vượt mép vẫn an toàn

    uint8_t s[2304] = {0}, q[2304] = {0};
    assert(!dh_changed(s, q, 2304)); memset(q, 200, 40); assert(dh_changed(s, q, 2304));

    double x=10,y=20,w=100,h=30; dh_to_portrait(3, 430, 932, &x,&y,&w,&h);
    assert(x==380 && y==10 && w==30 && h==100);
    x=10;y=20;w=100;h=30; dh_to_portrait(4, 430, 932, &x,&y,&w,&h);
    assert(x==20 && y==822 && w==30 && h==100);
    x=10;y=20;w=100;h=50; dh_drag_rect(0, 430, 932, 40, -50, 2000, &x,&y,&w,&h);
    assert(x==0 && y==882 && w==100 && h==50);                 // dời không ra khỏi màn hình
    x=10;y=20;w=100;h=50; dh_drag_rect(1|4, 430, 932, 40, 500, -500, &x,&y,&w,&h);
    assert(x==70 && y==0 && w==40 && h==70);                   // góc trên trái, không nhỏ quá mức
    puts("ok");
}
