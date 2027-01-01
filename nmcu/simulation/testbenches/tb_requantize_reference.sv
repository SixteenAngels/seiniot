module tb_requantize_reference;
 logic signed [31:0] acc=0,multiplier=0;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0,result;logic relu=0;
 longint signed a,b,product,divisor,expected;
 integer seed=921342;
 requantize dut(.*);
 task automatic check;
  begin
   a=$signed(acc);b=$signed(multiplier);product=a*b;divisor=64'sd1 <<< shift;
   // Division truncates toward zero; adjust to floor for negative products.
   if(shift==63) expected=(product<0)?-1:0;
   else begin
    expected=product/divisor;
    if(product<0 && product%divisor!=0) expected=expected-1;
   end
   expected=expected+$signed(zero_point);
   if(relu && expected<$signed(zero_point)) expected=$signed(zero_point);
   if(expected>127)expected=127;
   if(expected< -128)expected=-128;
   #1;
   if($signed(result)!==expected) $fatal(1,"acc=%0d mult=%0d shift=%0d zp=%0d relu=%0d got=%0d expected=%0d",acc,multiplier,shift,zero_point,relu,result,expected);
  end
 endtask
 initial begin
 for(integer i=0;i<3000;i=i+1) begin
  acc=$random(seed);multiplier=$random(seed);shift=$random(seed)&63;zero_point=$random(seed);relu=$random(seed)&1;
  if(i%3==0) begin acc=$signed($random(seed))%5000;multiplier=$signed($random(seed))%2000;end
  check();
 end
 acc=-1;multiplier=1;shift=1;zero_point=0;relu=0;check();
 acc=32'sh80000000;multiplier=32'sh80000000;shift=31;zero_point=-128;relu=0;check();
 acc=32'sh7fffffff;multiplier=32'sh80000000;shift=31;zero_point=127;relu=1;check();
 $display("PASS requantization 3003 independent arithmetic checks");$finish;
 end
endmodule
