-- =====================================================================
-- tb_helpers_pkg.vhd : funciones auxiliares SOLO para simulacion
-- (no se sintetiza). Version propia, inferida del uso en los testbenches
-- de las guias: word32_to_hex(vector de 32 bits) -> texto de 8 digitos hex.
-- Si un valor trae 'U'/'X' devuelve 'X' en ese digito (sin romper).
-- Uso:  library work;  use work.tb_helpers.all;
-- =====================================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package tb_helpers is
    function nibble_to_hex (n : std_logic_vector(3 downto 0)) return character;
    function word32_to_hex (w : std_logic_vector(31 downto 0)) return string;
end package tb_helpers;

package body tb_helpers is
    function nibble_to_hex (n : std_logic_vector(3 downto 0)) return character is
    begin
        if Is_X(n) then
            return 'X';
        end if;
        case n is
            when "0000" => return '0';  when "0001" => return '1';
            when "0010" => return '2';  when "0011" => return '3';
            when "0100" => return '4';  when "0101" => return '5';
            when "0110" => return '6';  when "0111" => return '7';
            when "1000" => return '8';  when "1001" => return '9';
            when "1010" => return 'A';  when "1011" => return 'B';
            when "1100" => return 'C';  when "1101" => return 'D';
            when "1110" => return 'E';  when others => return 'F';
        end case;
    end function;

    function word32_to_hex (w : std_logic_vector(31 downto 0)) return string is
        variable s : string(1 to 8);
    begin
        for i in 0 to 7 loop
            s(i + 1) := nibble_to_hex(w(31 - 4 * i downto 28 - 4 * i));
        end loop;
        return s;
    end function;
end package body tb_helpers;
