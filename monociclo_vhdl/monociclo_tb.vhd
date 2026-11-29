-- =====================================================================
-- monociclo_tb.vhd : simulacion del procesador completo
-- Ejecuta el programa de IM/instructions.txt (ver monociclo/programa.md).
-- Reloj de 10 ns, reset en el primer ciclo, 800 ns de simulacion.
-- Comprobacion: un "banco sombra" se actualiza con cada escritura a
-- registros que ocurre en el procesador (flanco de bajada del reloj) y al
-- final se compara con lo esperado. Las lecturas lw del final verifican
-- ademas el contenido de la memoria de datos.
-- Termina solo a los 800 ns. Ejecutar desde monociclo_vhdl/ con --vcd=monociclo_tb.vcd
-- =====================================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.TEXTIO.ALL;

entity monociclo_tb is
end entity monociclo_tb;

architecture testbench of monociclo_tb is
    signal clk, reset : std_logic := '0';
    signal dbg_pc, dbg_instr, dbg_wb, dbg_dmaddr, dbg_dmdata : std_logic_vector(31 downto 0);
    signal dbg_ruwr, dbg_dmwr : std_logic;
    signal dbg_rd : std_logic_vector(4 downto 0);
    constant T : time := 10 ns;
    type banco is array (0 to 31) of std_logic_vector(31 downto 0);
begin
    UUT : entity work.monociclo
        port map (clk => clk, reset => reset, dbg_pc => dbg_pc, dbg_instr => dbg_instr,
                  dbg_ruwr => dbg_ruwr, dbg_rd => dbg_rd, dbg_wb => dbg_wb,
                  dbg_dmwr => dbg_dmwr, dbg_dmaddr => dbg_dmaddr, dbg_dmdata => dbg_dmdata);

    -- El reloj se detiene solo a los 800 ns, asi la simulacion termina sin
    -- necesidad de --stop-time (en EDA Playground esa opcion no se puede usar).
    reloj : process
    begin
        while now < 800 ns loop
            clk <= '0'; wait for T/2;
            clk <= '1'; wait for T/2;
        end loop;
        wait;
    end process reloj;

    reset <= '1', '0' after T;      -- reset durante el primer ciclo

    -- Traza en consola: una linea por ciclo (PC e instruccion en hexadecimal)
    traza : process
        variable l : line;
        variable ciclo : integer := 0;
    begin
        while ciclo < 40 loop
            wait until falling_edge(clk);
            ciclo := ciclo + 1;
            write(l, string'("Ciclo "));
            write(l, ciclo);
            write(l, string'(" | PC=0x"));
            write(l, to_hstring(dbg_pc));
            write(l, string'(" | IR=0x"));
            write(l, to_hstring(dbg_instr));
            writeline(output, l);
        end loop;
        wait;
    end process traza;

    -- Banco sombra: copia lo que el procesador escribe en los registros
    sombra : process
        variable r : banco := (others => (others => '0'));
        variable n_err : natural := 0;

        procedure chk (nombre : string; idx : natural; esp : std_logic_vector(31 downto 0)) is
        begin
            if r(idx) /= esp then
                report "ERROR " & nombre & ": x" & integer'image(idx) & " incorrecto" severity error;
                n_err := n_err + 1;
            end if;
        end procedure;
    begin
        r(2) := x"FFFFFFFF";                       -- valor inicial de x2 en la RU
        while now < 700 ns loop
            wait until falling_edge(clk);
            if dbg_ruwr = '1' and dbg_rd /= "00000" and not Is_X(dbg_wb) then
                r(to_integer(unsigned(dbg_rd))) := dbg_wb;
            end if;
        end loop;

        chk("addi",  1, x"00000005");
        chk("addi",  2, x"0000000A");
        chk("add",   3, x"0000000F");
        chk("sub",   4, x"00000005");
        chk("lw",    5, x"0000000F");
        chk("lui (rs1 del campo imm no cuenta)", 6, x"12308000");
        chk("beq tomado: addi saltada", 7, x"00000000");
        chk("jal: PC+4 en rd", 8, x"00000028");
        chk("jal: addi saltada", 9, x"00000000");
        chk("slli", 10, x"00000014");
        chk("bucle blt", 12, x"00000005");
        chk("blt con signo: addi saltada", 17, x"00000000");
        chk("bltu sin signo: addi saltada", 18, x"00000000");
        chk("addi -1", 11, x"FFFFFFFF");
        chk("sw/lw palabra con 4 bytes distintos", 20, x"12308000");
        chk("sb/lb con signo",   21, x"FFFFFFFF");
        chk("sb/lbu sin signo",  22, x"000000FF");
        chk("sh/lh con signo",   23, x"FFFFFFFF");
        chk("lw mem[4]", 14, x"00000014");
        chk("lw mem[8]", 15, x"00000005");
        chk("x0 siempre 0", 0, x"00000000");

        assert dbg_pc = x"0000007C" report "ERROR: el PC no quedo en el bucle final (0x7C)" severity error;
        if n_err = 0 then
            report "=== monociclo: programa ejecutado, todo correcto ===" severity note;
        else
            report "=== monociclo: hubo errores ===" severity failure;
        end if;
        wait;
    end process sombra;
end architecture testbench;
