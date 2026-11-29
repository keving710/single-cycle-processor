-- =====================================================================
-- DM.vhd : Memoria de datos (256 bytes, little-endian)
--   * Sin reloj (igual que la guia de la clase 9): TODO es combinacional.
--   * Escritura: mientras DMWr='1' se escribe segun DMCtrl.
--   * Lectura: inmediata segun DMCtrl (el dato leido ya refleja lo escrito).
-- DMCtrl:
--   000 SB / LB   (byte, lectura con extension de signo)
--   001 SH / LH   (media palabra, lectura con extension de signo)
--   010 SW / LW   (palabra)
--   100 LBU       (byte sin signo)
--   101 LHU       (media palabra sin signo)
-- OJO: al no haber reloj, una escritura ocurre mientras DMWr='1'. En el
-- top hay que comprobar que DMWr/Address/DataWr no generen escrituras
-- espurias al cambiar de instruccion.
-- =====================================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity DM is
    port (
        Address : in  std_logic_vector(31 downto 0);
        DataWr  : in  std_logic_vector(31 downto 0);
        DMWr    : in  std_logic;
        DMCtrl  : in  std_logic_vector(2 downto 0);
        DataRd  : out std_logic_vector(31 downto 0)
    );
end entity DM;

architecture Behavioral of DM is
    type mem_type is array (0 to 255) of std_logic_vector(7 downto 0);
    signal mem : mem_type := (others => (others => '0'));

    -- Indice de byte (0..255); si la direccion trae 'U'/'X' usa 0
    function indice (a : std_logic_vector(31 downto 0); k : natural) return natural is
    begin
        if Is_X(a(7 downto 0)) then
            return k;
        else
            return (to_integer(unsigned(a(7 downto 0))) + k) mod 256;
        end if;
    end function;
begin
    -- Escritura (combinacional, sensible a DMWr)
    escritura : process (Address, DataWr, DMWr, DMCtrl)
    begin
        if true then
            if DMWr = '1' then
                case DMCtrl is
                    when "000" =>
                        mem(indice(Address, 0)) <= DataWr(7 downto 0);
                    when "001" =>
                        mem(indice(Address, 0)) <= DataWr(7 downto 0);
                        mem(indice(Address, 1)) <= DataWr(15 downto 8);
                    when "010" =>
                        mem(indice(Address, 0)) <= DataWr(7 downto 0);
                        mem(indice(Address, 1)) <= DataWr(15 downto 8);
                        mem(indice(Address, 2)) <= DataWr(23 downto 16);
                        mem(indice(Address, 3)) <= DataWr(31 downto 24);
                    when others =>
                        null;
                end case;
            end if;
        end if;
    end process escritura;

    -- Lectura (combinacional)
    lectura : process (Address, DMCtrl, mem)
        variable b0, b1, b2, b3 : std_logic_vector(7 downto 0);
        variable media          : std_logic_vector(15 downto 0);
        variable palabra        : std_logic_vector(31 downto 0);
    begin
        b0 := mem(indice(Address, 0));
        b1 := mem(indice(Address, 1));
        b2 := mem(indice(Address, 2));
        b3 := mem(indice(Address, 3));
        media   := b1 & b0;                 -- media palabra little-endian
        palabra := b3 & b2 & b1 & b0;       -- palabra little-endian
        case DMCtrl is
            when "000" => DataRd <= std_logic_vector(resize(signed(b0), 32));      -- LB
            when "001" => DataRd <= std_logic_vector(resize(signed(media), 32));   -- LH
            when "010" => DataRd <= palabra;                                       -- LW
            when "100" => DataRd <= x"000000" & b0;                                -- LBU
            when "101" => DataRd <= x"0000" & media;                               -- LHU
            when others => DataRd <= (others => '0');
        end case;
    end process lectura;
end architecture Behavioral;
