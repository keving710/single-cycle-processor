-- CU_tb.vhd : testbench de la unidad de control (7 opcodes + default)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity CU_tb is
end entity CU_tb;

architecture testbench of CU_tb is
    signal Opcode      : std_logic_vector(6 downto 0) := (others => '0');
    signal Function3   : std_logic_vector(2 downto 0) := (others => '0');
    signal Function7   : std_logic_vector(6 downto 0) := (others => '0');
    signal ImmSrc      : std_logic_vector(2 downto 0);
    signal ALUASrc, ALUBSrc, RUWr, DMWr : std_logic;
    signal BrOp        : std_logic_vector(4 downto 0);
    signal ALUOp       : std_logic_vector(3 downto 0);
    signal DMCtrl      : std_logic_vector(2 downto 0);
    signal RUDataWrSrc : std_logic_vector(1 downto 0);
begin
    UUT : entity work.CU
        port map (Opcode => Opcode, Function3 => Function3, Function7 => Function7,
                  ImmSrc => ImmSrc, ALUASrc => ALUASrc, ALUBSrc => ALUBSrc,
                  RUWr => RUWr, BrOp => BrOp, ALUOp => ALUOp, DMWr => DMWr,
                  DMCtrl => DMCtrl, RUDataWrSrc => RUDataWrSrc);

    estimulos : process
        procedure aplicar (op : std_logic_vector(6 downto 0);
                           f3 : std_logic_vector(2 downto 0);
                           f7 : std_logic_vector(6 downto 0)) is
        begin
            Opcode <= op; Function3 <= f3; Function7 <= f7;
            wait for 10 ns;
        end procedure;

        -- Comprueba TODAS las salidas de una vez
        procedure esperar (nombre : string;
                           e_imm : std_logic_vector(2 downto 0);
                           e_a, e_b, e_ruwr : std_logic;
                           e_br  : std_logic_vector(4 downto 0);
                           e_alu : std_logic_vector(3 downto 0);
                           e_dmwr : std_logic;
                           e_dmc : std_logic_vector(2 downto 0);
                           e_wb  : std_logic_vector(1 downto 0)) is
        begin
            assert ImmSrc = e_imm       report "ERROR " & nombre & ": ImmSrc"      severity error;
            assert ALUASrc = e_a        report "ERROR " & nombre & ": ALUASrc"     severity error;
            assert ALUBSrc = e_b        report "ERROR " & nombre & ": ALUBSrc"     severity error;
            assert RUWr = e_ruwr        report "ERROR " & nombre & ": RUWr"        severity error;
            assert BrOp = e_br          report "ERROR " & nombre & ": BrOp"        severity error;
            assert ALUOp = e_alu        report "ERROR " & nombre & ": ALUOp"       severity error;
            assert DMWr = e_dmwr        report "ERROR " & nombre & ": DMWr"        severity error;
            assert DMCtrl = e_dmc       report "ERROR " & nombre & ": DMCtrl"      severity error;
            assert RUDataWrSrc = e_wb   report "ERROR " & nombre & ": RUDataWrSrc" severity error;
        end procedure;
    begin
        -- Tipo R
        aplicar("0110011", "000", "0000000");
        esperar("ADD", "000", '0','0','1', "00000", "0000", '0', "000", "00");
        aplicar("0110011", "000", "0100000");
        esperar("SUB", "000", '0','0','1', "00000", "1000", '0', "000", "00");
        aplicar("0110011", "111", "0000000");
        esperar("AND", "000", '0','0','1', "00000", "0111", '0', "000", "00");
        aplicar("0110011", "101", "0100000");
        esperar("SRA", "000", '0','0','1', "00000", "1101", '0', "000", "00");
        aplicar("0110011", "011", "0000000");
        esperar("SLTU","000", '0','0','1', "00000", "0011", '0', "000", "00");

        -- Tipo I (ALU)
        aplicar("0010011", "000", "0000000");
        esperar("ADDI", "000", '0','1','1', "00000", "0000", '0', "000", "00");
        aplicar("0010011", "000", "1111111");   -- inmediato negativo: sigue siendo ADD
        esperar("ADDI neg", "000", '0','1','1', "00000", "0000", '0', "000", "00");
        aplicar("0010011", "001", "0000000");
        esperar("SLLI", "000", '0','1','1', "00000", "0001", '0', "000", "00");
        aplicar("0010011", "101", "0000000");
        esperar("SRLI", "000", '0','1','1', "00000", "0101", '0', "000", "00");
        aplicar("0010011", "101", "0100000");
        esperar("SRAI", "000", '0','1','1', "00000", "1101", '0', "000", "00");
        aplicar("0010011", "111", "0000000");
        esperar("ANDI", "000", '0','1','1', "00000", "0111", '0', "000", "00");
        aplicar("0010011", "010", "1111111");   -- SLTI: f7 se ignora
        esperar("SLTI", "000", '0','1','1', "00000", "0010", '0', "000", "00");

        -- Loads (DMCtrl = funct3)
        for i in 0 to 5 loop
            if i /= 3 then                      -- f3=011 no existe en RV32
                aplicar("0000011", std_logic_vector(to_unsigned(i, 3)), "0000000");
                esperar("LOAD f3=" & integer'image(i), "000", '0','1','1', "00000", "0000",
                        '0', std_logic_vector(to_unsigned(i, 3)), "01");
            end if;
        end loop;

        -- Stores
        for i in 0 to 2 loop
            aplicar("0100011", std_logic_vector(to_unsigned(i, 3)), "0000000");
            esperar("STORE f3=" & integer'image(i), "001", '0','1','0', "00000", "0000",
                    '1', std_logic_vector(to_unsigned(i, 3)), "00");
        end loop;

        -- Branches (BrOp = "01" & funct3)
        for i in 0 to 7 loop
            if i = 0 or i = 1 or i >= 4 then
                aplicar("1100011", std_logic_vector(to_unsigned(i, 3)), "0000000");
                esperar("BRANCH f3=" & integer'image(i), "101", '1','1','0',
                        "01" & std_logic_vector(to_unsigned(i, 3)), "0000", '0', "000", "00");
            end if;
        end loop;

        -- JAL
        aplicar("1101111", "000", "0000000");
        esperar("JAL", "110", '1','1','1', "11111", "0000", '0', "000", "10");

        -- LUI
        aplicar("0110111", "000", "0000000");
        esperar("LUI", "010", '0','1','1', "00000", "0000", '0', "000", "00");

        -- Opcodes sin implementar (JALR, AUIPC, invalido): valores seguros
        aplicar("1100111", "000", "0000000");
        esperar("JALR no impl", "000", '0','0','0', "00000", "0000", '0', "000", "00");
        aplicar("1111111", "111", "1111111");
        esperar("invalido",     "000", '0','0','0', "00000", "0000", '0', "000", "00");
        aplicar("0000000", "000", "0000000");
        esperar("cero",         "000", '0','0','0', "00000", "0000", '0', "000", "00");

        report "=== CU: pruebas terminadas ===" severity note;
        wait;
    end process estimulos;
end architecture testbench;
