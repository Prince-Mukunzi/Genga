import type {CSSProperties} from 'react';
import {colors, font} from './theme';

/** An iOS-style banner for a MoMo text. Every name, number and amount here is made up. */
export const Notification = ({body, style}: {body: string; style?: CSSProperties}) => (
  <div
    style={{
      width: 960,
      boxSizing: 'border-box',
      padding: '32px 36px',
      borderRadius: 56,
      display: 'flex',
      gap: 28,
      fontFamily: font,
      background: 'rgba(52,52,58,0.97)',
      border: '1.5px solid rgba(255,255,255,0.14)',
      boxShadow: '0 30px 80px rgba(0,0,0,0.65)',
      ...style,
    }}
  >
    <svg width="96" height="96" viewBox="0 0 96 96" style={{flexShrink: 0}}>
      <defs>
        <linearGradient id="messages" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#5BF675" />
          <stop offset="1" stopColor="#0CBD2A" />
        </linearGradient>
      </defs>
      <rect width="96" height="96" rx="22" fill="url(#messages)" />
      <path d="M48 20C30 20 17 31 17 45c0 8 4.5 15 11.5 19.5-.5 4.5-3 8-6 10.5 6 .3 11.5-1.8 15-4.8 3.3 1 6.800 1.500 10.500 1.500 18 0 31-11.700 31-26.700S66 20 48 20Z" fill="white" />
    </svg>
    <div style={{flex: 1, minWidth: 0}}>
      <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline'}}>
        <span style={{fontSize: 40, fontWeight: 700, color: colors.offWhite}}>M-Money</span>
        <span style={{fontSize: 32, color: colors.muted}}>now</span>
      </div>
      <div style={{marginTop: 6, fontSize: 36, lineHeight: 1.28, color: colors.offWhite, overflowWrap: 'anywhere'}}>{body}</div>
    </div>
  </div>
);

export const transfer = (amount: string, to: string, phone: string, time: string, fee: number, balance: number) =>
  `*165*S*${amount} RWF transferred to ${to} (${phone}) at 2026-12-01 ${time} .Fee: ${fee}RWF.Balance: ${balance}RWF.Dial *182*1*3# and send money abroad *RW#`;

export const purchase = (amount: string, by: string, time: string, balance: number, id: number) =>
  `*164*S*Y'ello, A transaction of ${amount} RWF by ${by} was completed at 2026-12-01 ${time}. Balance:${balance} RWF. Fee  0 RWF. FT Id: 1000000000${id}. ET  Id: 1000000000000000${id}.*RW#`;
