-- =====================================================================
-- CU.vhd : Unidad de control (combinacional)
-- Decodifica Opcode / Function3 / Function7 y genera las senales de
-- control del datapath. Patron: valores seguros por defecto y luego el
-- case sobrescribe lo que cambia segun el opcode.
--
-- ImmSrc : 000=I 001=S 101=B 010=U 110=J
-- ALUASrc: 0=rs1  1=PC          ALUBSrc: 0=rs2  1=inmediato
-- RUDataWrSrc: 00=ALU  01=DM  10=PC+4
-- BrOp   : 00000 secuencial, 11111 JAL, "01" & funct3 en ramas
-- DMCtrl : = funct3 en loads/stores
-- =====================================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity CU is
    port (
        Opcode      : in  std_logic_vector(6 downto 0);
        Function3   : in  std_logic_vector(2 downto 0);
        Function7   : in  std_logic_vector(6 downto 0);
        ImmSrc      : out std_logic_vector(2 downto 0);
        ALUASrc     : out std_logic;
        ALUBSrc     : out std_logic;
        RUWr        : out std_logic;
        BrOp        : out std_logic_vector(4 downto 0);
        ALUOp       : out std_logic_vector(3 downto 0);
        DMWr        : out std_logic;
        DMCtrl      : out std_logic_vector(2 downto 0);
        RUDataWrSrc : out std_logic_vector(1 downto 0)
    );
end entity CU;

architecture Behavioral of CU is
begin
    decodificar : process (Opcode, Function3, Function7)
    begin
        -- Valores seguros: no escribe registros ni memoria, no salta
        ImmSrc      <= "000";
        ALUASrc     <= '0';
        ALUBSrc     <= '0';
        RUWr        <= '0';
        BrOp        <= "00000";
        ALUOp       <= "0000";
        DMWr        <= '0';
        DMCtrl      <= "000";
        RUDataWrSrc <= "00";

        case Opcode is
            when "0110011" =>                       -- R
                RUWr  <= '1';
                ALUOp <= Function7(5) & Function3;

            when "0010011" =>                       -- I (ALU)
                ALUBSrc <= '1';
                RUWr    <= '1';
                if Function3 = "001" or Function3 = "101" then
                    ALUOp <= Function7(5) & Function3;   -- shifts leen f7[5]
                else
                    ALUOp <= '0' & Function3;            -- f7 es parte del inmediato
                end if;

            when "0000011" =>                       -- Load
                ALUBSrc     <= '1';
                RUWr        <= '1';
                DMCtrl      <= Function3;
                RUDataWrSrc <= "01";

            when "0100011" =>                       -- Store
                ImmSrc  <= "001";
                ALUBSrc <= '1';
                DMWr    <= '1';
                DMCtrl  <= Function3;

            when "1100011" =>                       -- Branch
                ImmSrc  <= "101";
                ALUASrc <= '1';
                ALUBSrc <= '1';
                BrOp    <= "01" & Function3;

            when "1101111" =>                       -- JAL
                ImmSrc      <= "110";
                ALUASrc     <= '1';
                ALUBSrc     <= '1';
                RUWr        <= '1';
                BrOp        <= "11111";
                RUDataWrSrc <= "10";

            when "0110111" =>                       -- LUI
                ImmSrc  <= "010";
                ALUBSrc <= '1';
                RUWr    <= '1';

            when others =>
                null;                               -- se quedan los valores seguros
        end case;
    end process decodificar;
end architecture Behavioral;
