export type Floor = 'office' | 'rooftop' | 'hall';
export type Profile = { name: string; role: string; color: string; emoji: string; status: string };
export type Avatar = Profile & { id: string; x: number; y: number; floor: Floor; mic: boolean; camera: boolean; sharing: boolean };
export type ChatMessage = { id: string; sender: string; name: string; text: string; scope: 'room' | 'nearby'; floor: Floor; time: number };
export const WIDTH = 1000, HEIGHT = 620, RADIUS = 150;
export const floors: Record<Floor, {name:string; description:string}> = {
  office: {name:'Main Office',description:'A little closer, from anywhere.'},
  rooftop: {name:'Rooftop Patio',description:'A change of scenery and a little fresh air.'},
  hall: {name:'Town Hall',description:'Make space for the whole team.'},
};
export const statuses = ['Available','Heads Down','In Meeting','Coffee Break'];
export const colors = ['#aa8cf4','#f6ae7b','#79d6ba','#ef92b6','#7ebafa','#f3d077'];
export const emojis = ['🧑‍🚀','🦊','🐱','🐼','🐸','🤖','🦄','🐻','🐙'];
export const reactionOptions = ['👋','🎉','❤️','💡','😂'];
export const defaultProfile: Profile = {name:'',role:'',color:colors[0],emoji:'🧑‍🚀',status:'Available'};
export const zones = [
  {id:'lounge', name:'Lounge', x:48,y:64,w:405,h:224, fill:'#435747', edge:'#697b5b', accent:'#cee1a9', pattern:'boards', private:false},
  {id:'meeting', name:'Meeting Room', x:547,y:64,w:405,h:224, fill:'#45455e', edge:'#6e668d', accent:'#d3c4fb', pattern:'boards', private:true},
  {id:'focus', name:'Focus Pods', x:48,y:332,w:405,h:224, fill:'#35555a', edge:'#50777a', accent:'#a5e2da', pattern:'boards', private:true},
  {id:'cafe', name:'Café & Bar', x:547,y:332,w:405,h:224, fill:'#725444', edge:'#9b7455', accent:'#f6cc9a', pattern:'tiles', private:false},
];
export function acoustic(a: Avatar) {
  if (a.floor !== 'office') return '';
  const zone = zones.find(z => z.private && a.x >= z.x && a.x <= z.x+z.w && a.y >= z.y && a.y <= z.y+z.h);
  if (zone?.id === 'focus' && a.y > 405 && a.y < 510 && a.x > 71 && a.x < 429) return `pod-${Math.min(3, Math.floor((a.x-71)/90))}`;
  return zone?.id ?? '';
}
export function signal(a:Avatar,b:Avatar) {
  if (a.id === b.id || a.floor !== b.floor || acoustic(a) !== acoustic(b)) return 0;
  return Math.max(0, Math.round((1 - Math.hypot(a.x-b.x,a.y-b.y)/RADIUS)*100));
}
export const startPoint = {x:470,y:306};

export function randomStartPoint(): { x: number; y: number } {
  return {
    x: Math.round(startPoint.x + (Math.random() * 110 - 55)),
    y: Math.round(startPoint.y + (Math.random() * 70 - 35)),
  };
}

export type RoomInfo = {
  id: string;
  title: string;
  hostName: string;
  floor: Floor;
  isMine?: boolean;
};

export type LiveRoomPeer = {
  id: string;
  name: string;
  role: string;
  color: string;
  emoji: string;
  status: string;
  floor: Floor;
};

export type LiveRoomStatus = {
  ok: boolean;
  room: string;
  title?: string;
  hostName?: string;
  count: number;
  peers: LiveRoomPeer[];
  offline?: boolean;
};

export function sanitizeRoomId(raw: string): string {
  return raw.trim().replace(/[^a-zA-Z0-9_-]/g, '-').replace(/-+/g, '-').replace(/^-|-$/g, '').slice(0, 64);
}

export function createRoomSlug(title: string): string {
  const base = title
    .toLowerCase()
    .replace(/['’]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 42) || 'office';
  const suffix = Math.random().toString(36).slice(2, 6);
  return `${base}-${suffix}`;
}

export function formatRoomTitle(roomId: string, hostName?: string): string {
  if (hostName) return `${hostName}'s Room`;
  const cleaned = roomId.replace(/-[a-z0-9]{4}$/i, '').replace(/[-_]+/g, ' ').trim();
  if (!cleaned) return 'Olympia Room';
  return cleaned.replace(/\b\w/g, (ch) => ch.toUpperCase());
}

export function buildInviteUrl(
  room: { id: string; title?: string; hostName?: string; floor?: Floor },
  origin: string,
): string {
  const url = new URL('/', origin);
  url.searchParams.set('room', room.id);
  if (room.floor && room.floor !== 'office') url.searchParams.set('floor', room.floor);
  if (room.hostName?.trim()) url.searchParams.set('host', room.hostName.trim());
  if (room.title?.trim()) url.searchParams.set('title', room.title.trim());
  return url.href;
}
