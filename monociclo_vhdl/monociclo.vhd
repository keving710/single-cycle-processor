-- =====================================================================
-- monociclo.vhd : procesador RISC-V RV32I monociclo (top-level)
-- No tiene logica propia salvo 3 multiplexores y un sumador PC+4:
-- instancia los 9 modulos y los conecta.
--
--   instr[6:0]   -> opcode      instr[11:7]  -> rd
--   instr[14:12] -> funct3      instr[19:15] -> rs1
--   instr[31:25] -> funct7      instr[24:20] -> rs2    instr[31:7] -> IU
--
-- Multiplexores:
--   A  de la ALU : ALUASrc=0 -> rs1, 1 -> PC  (LUI fuerza A=0, ver nota)
--   B  de la ALU : ALUBSrc=0 -> rs2, 1 -> inmediato
--   Write-back   : RUDataWrSrc 00 -> ALU, 01 -> DM, 10 -> PC+4
--
-- NOTA LUI: en LUI los bits [19:15] de la instruccion son parte del
-- inmediato, no un registro. Si la ALU sumara rs1, el resultado seria
-- erroneo; por eso A se fuerza a 0 cuando opcode = 0110111.
--
-- NOTA DM: la guia del DM no tiene reloj y escribe mientras DMWr='1'. Al
-- cambiar de instruccion, DMWr (CU) se actualiza antes que la direccion
-- (ALU), y durante unos deltas se podia escribir en una direccion falsa
-- (ej. un sb con la direccion decodificada aun como tipo I). Para evitarlo
-- la escritura solo se habilita con clk='0' (segunda mitad del ciclo),
-- cuando todas las senales ya se estabilizaron: dm_wr_g = dm_wr and not clk.
--
-- Puertos dbg_*: solo para observar en simulacion (GTKWave y testbench).
-- =====================================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity monociclo is
    port (
        clk        : in  std_logic;
        reset      : in  std_logic;
        dbg_pc     : out std_logic_vector(31 downto 0);
        dbg_instr  : out std_logic_vector(31 downto 0);
        -- observacion extra (opcional)
        dbg_ruwr   : out std_logic;
        dbg_rd     : out std_logic_vector(4 downto 0);
        dbg_wb     : out std_logic_vector(31 downto 0);
        dbg_dmwr   : out std_logic;
        dbg_dmaddr : out std_logic_vector(31 downto 0);
        dbg_dmdata : out std_logic_vector(31 downto 0)
    );
end entity monociclo;

architecture Structural of monociclo is
    -- PC / siguiente PC
    signal pc, next_pc, pc_mas4 : std_logic_vector(31 downto 0);
    signal next_pc_src          : std_logic;
    -- instruccion y sus campos
    signal instr : std_logic_vector(31 downto 0);
    signal opcode, funct7 : std_logic_vector(6 downto 0);
    signal funct3 : std_logic_vector(2 downto 0);
    signal rs1, rs2, rd : std_logic_vector(4 downto 0);
    -- senales de control (salen de la CU)
    signal imm_src      : std_logic_vector(2 downto 0);
    signal alu_a_src, alu_b_src, ru_wr, dm_wr, dm_wr_g : std_logic;
    signal br_op        : std_logic_vector(4 downto 0);
    signal alu_op       : std_logic_vector(3 downto 0);
    signal dm_ctrl      : std_logic_vector(2 downto 0);
    signal wb_src       : std_logic_vector(1 downto 0);
    -- datos
    signal ru_rs1, ru_rs2, imm_ext, alu_a, alu_b, alu_s, dm_rd, wb_data
           : std_logic_vector(31 downto 0);
begin
    -- Campos de la instruccion
    opcode <= instr(6 downto 0);
    rd     <= instr(11 downto 7);
    funct3 <= instr(14 downto 12);
    rs1    <= instr(19 downto 15);
    rs2    <= instr(24 downto 20);
    funct7 <= instr(31 downto 25);

    -- Fetch
    u_pc : entity work.PC
        port map (clk => clk, reset => reset, PC_in => next_pc, PC_out => pc);
    u_im : entity work.IM
        port map (address => pc, instruction => instr);
    u_mux_pc : entity work.MuxPC
        port map (PC_4 => pc, AluJump => alu_s, NextPCSrc => next_pc_src, NextPC => next_pc);

    -- Control e inmediatos
    u_cu : entity work.CU
        port map (Opcode => opcode, Function3 => funct3, Function7 => funct7,
                  ImmSrc => imm_src, ALUASrc => alu_a_src, ALUBSrc => alu_b_src,
                  RUWr => ru_wr, BrOp => br_op, ALUOp => alu_op, DMWr => dm_wr,
                  DMCtrl => dm_ctrl, RUDataWrSrc => wb_src);
    u_iu : entity work.IU
        port map (imm => instr(31 downto 7), src => imm_src, ext => imm_ext);

    -- Registros
    u_ru : entity work.RU
        port map (clk => clk, ruWr => ru_wr, rs1 => rs1, rs2 => rs2, rd => rd,
                  DataWr => wb_data, ruRs1 => ru_rs1, ruRs2 => ru_rs2);

    -- ALU con sus multiplexores de entrada
    alu_a <= (others => '0') when opcode = "0110111" else   -- LUI: A = 0
             pc              when alu_a_src = '1'    else
             ru_rs1;
    alu_b <= imm_ext when alu_b_src = '1' else ru_rs2;
    u_alu : entity work.ALU
        port map (A => alu_a, B => alu_b, ALUop => alu_op, ALUS => alu_s);

    -- Saltos y memoria de datos (escritura habilitada solo con clk='0')
    dm_wr_g <= dm_wr and (not clk);
    u_bu : entity work.BU
        port map (A => ru_rs1, B => ru_rs2, BrOp => br_op, NextPCSrc => next_pc_src);
    u_dm : entity work.DM
        port map (Address => alu_s, DataWr => ru_rs2, DMWr => dm_wr_g,
                  DMCtrl => dm_ctrl, DataRd => dm_rd);

    -- Write-back
    pc_mas4 <= std_logic_vector(unsigned(pc) + 4);
    with wb_src select
        wb_data <= alu_s   when "00",
                   dm_rd   when "01",
                   pc_mas4 when "10",
                   alu_s   when others;

    -- Depuracion
    dbg_pc     <= pc;
    dbg_instr  <= instr;
    dbg_ruwr   <= ru_wr;
    dbg_rd     <= rd;
    dbg_wb     <= wb_data;
    dbg_dmwr   <= dm_wr_g;
    dbg_dmaddr <= alu_s;
    dbg_dmdata <= ru_rs2;
end architecture Structural;
